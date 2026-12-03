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

// The generated schema files describe every released layout, so each test can
// build a database from an older release, open it with the current code and
// check what the migration preserved.
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flauncher/database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'generated_migrations/schema_v1.dart' as v1;
import 'generated_migrations/schema_v2.dart' as v2;
import 'generated_migrations/schema_v3.dart' as v3;
import 'generated_migrations/schema_v4.dart' as v4;
import 'generated_migrations/schema_v5.dart' as v5;

void main() {
  late Directory directory;
  late String path;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('litetv-migration');
    path = p.join(directory.path, 'db.sqlite');
  });

  tearDown(() {
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  });

  /// Opens the current database on a file written by an older release.
  Future<FLauncherDatabase> upgrade() async {
    final database = FLauncherDatabase(DatabaseConnection(NativeDatabase(File(path))));
    await database.customStatement('SELECT 1');
    return database;
  }

  /// The guide table is created by the newest migration, not only by onCreate.
  Future<void> expectGuideTable(FLauncherDatabase database) async {
    final from = DateTime.utc(2026, 12, 3, 20);
    final to = from.add(const Duration(hours: 1));
    await database.replaceGuide({
      'one': [(startsAt: from.millisecondsSinceEpoch, endsAt: to.millisecondsSinceEpoch, title: 'Evening news')],
    });
    final window = await database.guideWindow('one', from.subtract(const Duration(hours: 1)), to);
    expect(window.single.title, 'Evening news');
    expect(await database.countProgrammes(), 1);

    await database.pruneGuide(to.add(const Duration(hours: 1)));
    expect(await database.countProgrammes(), 0);
  }

  test('v1 keeps applications, categories and their order', () async {
    final old = v1.DatabaseAtV1(NativeDatabase(File(path)));
    await old.into(old.apps).insert(
          v1.AppsCompanion.insert(
            packageName: "me.efesser.flauncher",
            name: "FLauncher",
            className: ".MainActivity",
            version: "0.0.1",
            icon: Value(Uint8List.fromList([0x01])),
            banner: Value(Uint8List.fromList([0x02])),
          ),
        );
    final categoryId = await old.into(old.categories).insert(
          v1.CategoriesCompanion.insert(name: "Applications", order: 0),
        );
    await old.into(old.appsCategories).insert(
          v1.AppsCategoriesCompanion.insert(categoryId: categoryId, appPackageName: "me.efesser.flauncher", order: 0),
        );
    await old.close();

    final db = await upgrade();

    final app = await db.select(db.apps).getSingle();
    expect(app.packageName, "me.efesser.flauncher");
    expect(app.name, "FLauncher");
    expect(app.version, "0.0.1");
    expect(app.icon, Uint8List.fromList([0x01]));
    expect(app.banner, Uint8List.fromList([0x02]));
    expect(app.hidden, false);
    expect(app.sideloaded, false);

    final category = await db.select(db.categories).getSingle();
    expect(category.id, 1);
    expect(category.name, "Applications");
    expect(category.order, 0);
    expect(category.sort, CategorySort.manual);
    expect(category.type, CategoryType.grid);
    expect(category.columnsCount, 6);
    expect(category.rowHeight, 110);

    final appsCategory = await db.select(db.appsCategories).getSingle();
    expect(appsCategory.appPackageName, "me.efesser.flauncher");
    expect(appsCategory.categoryId, 1);
    expect(appsCategory.order, 0);

    await expectGuideTable(db);
    await db.close();
  });

  test('v2 keeps applications and categories', () async {
    final old = v2.DatabaseAtV2(NativeDatabase(File(path)));
    await old.into(old.apps).insert(
          v2.AppsCompanion.insert(
            packageName: "me.efesser.flauncher",
            name: "FLauncher",
            version: "0.0.1",
            icon: Value(Uint8List.fromList([0x01])),
            banner: Value(Uint8List.fromList([0x02])),
          ),
        );
    final categoryId = await old.into(old.categories).insert(
          v2.CategoriesCompanion.insert(name: "Applications", order: 0),
        );
    await old.into(old.appsCategories).insert(
          v2.AppsCategoriesCompanion.insert(categoryId: categoryId, appPackageName: "me.efesser.flauncher", order: 0),
        );
    await old.close();

    final db = await upgrade();

    final app = await db.select(db.apps).getSingle();
    expect(app.name, "FLauncher");
    expect(app.hidden, false);
    expect(app.sideloaded, false);
    final category = await db.select(db.categories).getSingle();
    expect(category.name, "Applications");
    expect(category.type, CategoryType.grid);
    expect((await db.select(db.appsCategories).getSingle()).categoryId, 1);

    await expectGuideTable(db);
    await db.close();
  });

  test('v3 keeps applications and categories', () async {
    final old = v3.DatabaseAtV3(NativeDatabase(File(path)));
    await old.into(old.apps).insert(
          v3.AppsCompanion.insert(
            packageName: "me.efesser.flauncher",
            name: "FLauncher",
            version: "0.0.1",
            icon: Value(Uint8List.fromList([0x01])),
            banner: Value(Uint8List.fromList([0x02])),
          ),
        );
    final categoryId = await old.into(old.categories).insert(
          v3.CategoriesCompanion.insert(name: "Applications", order: 0),
        );
    await old.into(old.appsCategories).insert(
          v3.AppsCategoriesCompanion.insert(categoryId: categoryId, appPackageName: "me.efesser.flauncher", order: 0),
        );
    await old.close();

    final db = await upgrade();

    expect((await db.select(db.apps).getSingle()).name, "FLauncher");
    expect((await db.select(db.categories).getSingle()).rowHeight, 110);
    await expectGuideTable(db);
    await db.close();
  });

  test('v4 keeps applications and categories', () async {
    final old = v4.DatabaseAtV4(NativeDatabase(File(path)));
    await old.into(old.apps).insert(
          v4.AppsCompanion.insert(
            packageName: "me.efesser.flauncher",
            name: "FLauncher",
            version: "0.0.1",
            icon: Value(Uint8List.fromList([0x01])),
            banner: Value(Uint8List.fromList([0x02])),
          ),
        );
    final categoryId = await old.into(old.categories).insert(
          v4.CategoriesCompanion.insert(name: "Applications", type: Value(1), order: 0),
        );
    await old.into(old.appsCategories).insert(
          v4.AppsCategoriesCompanion.insert(categoryId: categoryId, appPackageName: "me.efesser.flauncher", order: 0),
        );
    await old.close();

    final db = await upgrade();

    expect((await db.select(db.apps).getSingle()).sideloaded, false);
    expect((await db.select(db.categories).getSingle()).type, CategoryType.grid);
    await expectGuideTable(db);
    await db.close();
  });

  test('v5 gains the guide table and keeps existing rows', () async {
    final old = v5.DatabaseAtV5(NativeDatabase(File(path)));
    await old.into(old.apps).insert(
          v5.AppsCompanion.insert(packageName: "org.example.player", name: "Player", version: "2.0"),
        );
    await old.close();

    final db = await upgrade();

    expect((await db.select(db.apps).getSingle()).packageName, "org.example.player");
    await expectGuideTable(db);
    await db.close();
  });

  test('a fresh database starts with the current schema', () async {
    final db = await upgrade();

    expect(await db.countProgrammes(), 0);
    await expectGuideTable(db);
    await db.close();
  });
}
