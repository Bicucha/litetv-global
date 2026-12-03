/*
 * FLauncher
 * Copyright (C) 2021  Étienne Fesser
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <https://www.gnu.org/licenses/>.
 */

import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

part 'database.drift.dart';

class Apps extends Table {
  TextColumn get packageName => text()();

  TextColumn get name => text()();

  TextColumn get version => text()();

  BlobColumn get banner => blob().nullable()();

  BlobColumn get icon => blob().nullable()();

  BoolColumn get hidden => boolean().withDefault(Constant(false))();

  BoolColumn get sideloaded => boolean().withDefault(Constant(false))();

  @override
  Set<Column> get primaryKey => {packageName};
}

@DataClassName("Category")
class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();

  TextColumn get name => text()();

  IntColumn get sort => intEnum<CategorySort>().withDefault(Constant(0))();

  IntColumn get type => intEnum<CategoryType>().withDefault(Constant(0))();

  IntColumn get rowHeight => integer().withDefault(Constant(110))();

  IntColumn get columnsCount => integer().withDefault(Constant(6))();

  IntColumn get order => integer()();
}

@DataClassName("AppCategory")
class AppsCategories extends Table {
  IntColumn get categoryId => integer().customConstraint("REFERENCES categories(id) ON DELETE CASCADE")();

  TextColumn get appPackageName => text().customConstraint("REFERENCES apps(package_name) ON DELETE CASCADE")();

  IntColumn get order => integer()();

  @override
  Set<Column> get primaryKey => {categoryId, appPackageName};
}

/// One XMLTV programme per channel. The guide lives in SQLite so a month of
/// listings for thousands of channels never has to be held in memory: the UI
/// reads a window around now and the rest stays on disk.
@DataClassName("EpgProgramme")
class EpgProgrammes extends Table {
  TextColumn get guideId => text()();

  /// Programme start and end, in milliseconds since the Unix epoch (UTC).
  IntColumn get startsAt => integer()();

  IntColumn get endsAt => integer()();

  TextColumn get title => text()();

  @override
  Set<Column> get primaryKey => {guideId, startsAt};
}

class CategoryWithApps {
  final Category category;
  final List<App> applications;

  CategoryWithApps(this.category, this.applications);
}

enum CategorySort {
  manual,
  alphabetical,
}

enum CategoryType {
  row,
  grid,
}

@DriftDatabase(tables: [Apps, Categories, AppsCategories, EpgProgrammes])
class FLauncherDatabase extends _$FLauncherDatabase {
  late final bool wasCreated;

  FLauncherDatabase(DatabaseConnection databaseConnection) : super(databaseConnection);

  FLauncherDatabase.inMemory() : super(LazyDatabase(() => NativeDatabase.memory()));

  @override
  int get schemaVersion => 6;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (migrator) async {
          await migrator.createAll();
          await _createEpgIndexes();
        },
        onUpgrade: (migrator, from, to) async {
          if (from <= 1) {
            // ignore: experimental_member_use
            await migrator.alterTable(TableMigration(apps, newColumns: [apps.hidden, apps.sideloaded]));
          }
          if (from <= 2 && from != 1) {
            await migrator.addColumn(apps, apps.hidden);
          }
          if (from <= 3) {
            await migrator.addColumn(categories, categories.sort);
            await migrator.addColumn(categories, categories.type);
            await migrator.addColumn(categories, categories.rowHeight);
            await migrator.addColumn(categories, categories.columnsCount);
            await (update(categories)..where((tbl) => tbl.name.equals("Applications")))
                .write(CategoriesCompanion(type: Value(CategoryType.grid)));
          }
          if (from <= 4 && from != 1) {
            await migrator.addColumn(apps, apps.sideloaded);
          }
          if (from <= 5) {
            // The guide moved from one JSON file into SQLite.
            await migrator.createTable(epgProgrammes);
            await _createEpgIndexes();
          }
        },
        beforeOpen: (openingDetails) async {
          await customStatement('PRAGMA foreign_keys = ON;');
          await customStatement('PRAGMA journal_mode = WAL;');
          await _createEpgIndexes();
          wasCreated = openingDetails.wasCreated;
        },
      );

  /// Window queries read by time range, so the guide index covers them.
  Future<void> _createEpgIndexes() => customStatement(
        'CREATE INDEX IF NOT EXISTS epg_programmes_window ON epg_programmes (starts_at, ends_at);',
      );

  Future<List<App>> listApplications() =>
      (select(apps)..orderBy([(expr) => OrderingTerm.asc(expr.name.lower())])).get();

  /// Reads the columns the home screen needs for layout without moving the
  /// icon and banner blobs through memory. Artwork is merged from the previous
  /// snapshot, so a routine refresh does not re-read megabytes of PNG data.
  Future<List<App>> listApplicationMetadata() async {
    final query = selectOnly(apps)
      ..addColumns([apps.packageName, apps.name, apps.version, apps.hidden, apps.sideloaded])
      ..orderBy([OrderingTerm.asc(apps.name.lower())]);
    final rows = await query.get();
    return [
      for (final row in rows)
        App(
          packageName: row.read(apps.packageName)!,
          name: row.read(apps.name)!,
          version: row.read(apps.version)!,
          hidden: row.read(apps.hidden)!,
          sideloaded: row.read(apps.sideloaded)!,
        ),
    ];
  }

  /// Loads the artwork of one application, for tiles that are about to be shown.
  Future<App?> readApplicationArtwork(String packageName) => (select(apps)
        ..where((tbl) => tbl.packageName.equals(packageName)))
      .getSingleOrNull();

  Future<void> persistApps(List<AppsCompanion> applications) =>
      batch((batch) => batch.insertAllOnConflictUpdate(apps, applications));

  Future<void> updateApp(String packageName, AppsCompanion value) =>
      (update(apps)..where((tbl) => tbl.packageName.equals(packageName))).write(value);

  Future<void> deleteApps(List<String> packageNames) =>
      (delete(apps)..where((tbl) => tbl.packageName.isIn(packageNames))).go();

  Future<void> insertCategory(CategoriesCompanion category) => into(categories).insert(category);

  Future<void> deleteCategory(int id) => (delete(categories)..where((tbl) => tbl.id.equals(id))).go();

  Future<void> updateCategories(List<CategoriesCompanion> values) => batch(
        (batch) {
          for (final value in values) {
            batch.update<$CategoriesTable, Category>(
              categories,
              value,
              where: (table) => (table.id.equals(value.id.value)),
            );
          }
        },
      );

  Future<void> updateCategory(int id, CategoriesCompanion value) =>
      (update(categories)..where((tbl) => tbl.id.equals(id))).write(value);

  Future<void> deleteAppCategory(int categoryId, String packageName) => (delete(appsCategories)
        ..where((tbl) => tbl.categoryId.equals(categoryId) & tbl.appPackageName.equals(packageName)))
      .go();

  Future<void> insertAppsCategories(List<AppsCategoriesCompanion> value) =>
      batch((batch) => batch.insertAll(appsCategories, value, mode: InsertMode.insertOrIgnore));

  Future<void> replaceAppsCategories(List<AppsCategoriesCompanion> value) =>
      batch((batch) => batch.replaceAll(appsCategories, value));

  Future<List<CategoryWithApps>> listCategoriesWithVisibleApps() async {
    final query = select(categories).join([
      leftOuterJoin(appsCategories, appsCategories.categoryId.equalsExp(categories.id)),
      leftOuterJoin(apps, apps.packageName.equalsExp(appsCategories.appPackageName) & apps.hidden.equals(false)),
    ]);
    query.orderBy([
      OrderingTerm.asc(categories.order),
      OrderingTerm.asc(
        categories.sort.caseMatch(
          when: {Constant(0): appsCategories.order, Constant(1): apps.name.lower()},
        ),
      ),
    ]);

    final result = await query.get();
    final categoriesToApps = <Category, List<App>>{};
    for (final row in result) {
      final category = row.readTable(categories);
      final app = row.readTableOrNull(apps);
      final categoryToApps = categoriesToApps.putIfAbsent(category, () => []);
      if (app != null) {
        categoryToApps.add(app);
      }
    }
    return categoriesToApps.entries.map((entry) => CategoryWithApps(entry.key, entry.value)).toList();
  }

  /// Programmes for a channel that overlap a time range, ordered by start.
  Future<List<EpgProgramme>> guideWindow(String guideId, DateTime from, DateTime to) => (select(epgProgrammes)
        ..where(
          (tbl) =>
              tbl.guideId.equals(guideId) &
              tbl.endsAt.isBiggerThanValue(from.millisecondsSinceEpoch) &
              tbl.startsAt.isSmallerThanValue(to.millisecondsSinceEpoch),
        )
        ..orderBy([(tbl) => OrderingTerm.asc(tbl.startsAt)]))
      .get();

  /// Replaces the stored guide in one transaction, so a broken import cannot
  /// leave half a schedule behind.
  Future<void> replaceGuide(Map<String, List<({int startsAt, int endsAt, String title})>> guide) =>
      transaction(() async {
        await delete(epgProgrammes).go();
        for (final entry in guide.entries) {
          if (entry.value.isEmpty) continue;
          await batch(
            (batch) => batch.insertAll(
              epgProgrammes,
              [
                for (final row in entry.value)
                  EpgProgrammesCompanion.insert(
                    guideId: entry.key,
                    startsAt: row.startsAt,
                    endsAt: row.endsAt,
                    title: row.title,
                  ),
              ],
              mode: InsertMode.insertOrReplace,
            ),
          );
        }
      });

  /// Drops programmes that ended before [before]; the guide is not kept forever.
  Future<int> pruneGuide(DateTime before) => (delete(epgProgrammes)
        ..where((tbl) => tbl.endsAt.isSmallerThanValue(before.millisecondsSinceEpoch)))
      .go();

  Future<int> countProgrammes() async {
    final expression = epgProgrammes.guideId.count();
    final query = selectOnly(epgProgrammes)..addColumns([expression]);
    return (await query.getSingle()).read(expression) ?? 0;
  }

  /// Every programme in a time range, across all channels. The importer keeps
  /// the stored guide to a few days, so this stays small enough to group.
  Future<List<EpgProgramme>> guideRange(DateTime from, DateTime to) => (select(epgProgrammes)
        ..where(
          (tbl) =>
              tbl.endsAt.isBiggerThanValue(from.millisecondsSinceEpoch) &
              tbl.startsAt.isSmallerThanValue(to.millisecondsSinceEpoch),
        )
        ..orderBy([(tbl) => OrderingTerm.asc(tbl.guideId), (tbl) => OrderingTerm.asc(tbl.startsAt)]))
      .get();

  Future<int?> nextAppCategoryOrder(int categoryId) async {
    final query = selectOnly(appsCategories);
    final maxExpression = coalesce([appsCategories.order.max(), Constant(-1)]) + Constant(1);
    query.addColumns([maxExpression]);
    query.where(appsCategories.categoryId.equals(categoryId));
    final result = await query.getSingle();
    return result.read(maxExpression);
  }
}

DatabaseConnection connect() => DatabaseConnection.delayed(() async {
      final dbFolder = await getApplicationDocumentsDirectory();
      final file = File(path.join(dbFolder.path, 'db.sqlite'));
      return DatabaseConnection(NativeDatabase.createInBackground(file, logStatements: kDebugMode));
    }());
