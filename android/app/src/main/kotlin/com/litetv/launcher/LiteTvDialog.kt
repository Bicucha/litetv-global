package com.litetv.launcher

import android.app.Activity
import android.app.Dialog
import android.content.Context
import android.graphics.Color
import android.graphics.drawable.ColorDrawable
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.StateListDrawable
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView

/**
 * Dialogs drawn by the launcher itself (USB browsing, the player channel list and
 * player diagnostics) used to be stock Android alerts, which looked nothing like
 * LiteTV. This helper draws the same card the Flutter screens use: a rounded
 * surface, an accent focus ring and the launcher palette.
 */
internal class LiteTvDialog(private val activity: Activity) {
    private val preferences = activity.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
    private val dark = preferences.getBoolean("flutter.dark_theme", true)

    private val surface = palette(0xff12161e.toInt(), 0xfff2f5fa.toInt())
    private val outline = palette(0xff353e4d.toInt(), 0xffc5d0e0.toInt())
    private val titleColor = palette(0xfff6f8fc.toInt(), 0xff192232.toInt())
    private val bodyColor = palette(0xffaeb7c6.toInt(), 0xff48566a.toInt())
    private val accent = palette(0xff83a1ff.toInt(), 0xff315aba.toInt())
    private val onAccent = palette(0xff141c2a.toInt(), 0xffffffff.toInt())
    private val focusFill = palette(0xff334b74.toInt(), 0xffd9e4fa.toInt())
    private val focusRing = palette(0xffffffff.toInt(), 0xff192232.toInt())

    private fun palette(darkValue: Int, lightValue: Int): Int = if (dark) darkValue else lightValue

    private fun dp(value: Int): Int = (value * activity.resources.displayMetrics.density + 0.5f).toInt()

    private fun radius(value: Int): Float = value * activity.resources.displayMetrics.density

    private fun shaped(fill: Int, corner: Int, stroke: Int = 0, strokeColor: Int = Color.TRANSPARENT) =
        GradientDrawable().apply {
            cornerRadius = radius(corner)
            setColor(fill)
            if (stroke > 0) setStroke(dp(stroke), strokeColor)
        }

    private fun stateful(corner: Int, fill: Int): StateListDrawable = StateListDrawable().apply {
        addState(intArrayOf(android.R.attr.state_focused), shaped(focusFill, corner, 3, focusRing))
        addState(intArrayOf(android.R.attr.state_pressed), shaped(focusFill, corner, 3, focusRing))
        addState(intArrayOf(), shaped(fill, corner, 1, Color.TRANSPARENT))
    }

    private fun label(text: String, size: Int, color: Int, bold: Boolean = false) = TextView(activity).apply {
        this.text = text
        setTextColor(color)
        setTextSize(TypedValue.COMPLEX_UNIT_SP, size.toFloat())
        if (bold) setTypeface(typeface, android.graphics.Typeface.BOLD)
        setLineSpacing(dp(3).toFloat(), 1f)
    }

    private fun card(): LinearLayout = LinearLayout(activity).apply {
        orientation = LinearLayout.VERTICAL
        setPadding(dp(24), dp(22), dp(24), dp(18))
        background = shaped(surface, 16, 1, outline)
        isFocusable = true
        isFocusableInTouchMode = true
    }

    private fun button(text: String, filled: Boolean, onClick: () -> Unit): TextView = TextView(activity).apply {
        this.text = text
        setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
        gravity = Gravity.CENTER
        setPadding(dp(22), dp(11), dp(22), dp(11))
        isFocusable = true
        isFocusableInTouchMode = true
        setTextColor(if (filled) onAccent else accent)
        background = if (filled) {
            StateListDrawable().apply {
                addState(intArrayOf(android.R.attr.state_focused), shaped(accent, 10, 3, focusRing))
                addState(intArrayOf(android.R.attr.state_pressed), shaped(accent, 10, 3, focusRing))
                addState(intArrayOf(), shaped(accent, 10))
            }
        } else {
            stateful(10, Color.TRANSPARENT)
        }
        setOnClickListener { onClick() }
        layoutParams = LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.WRAP_CONTENT,
            ViewGroup.LayoutParams.WRAP_CONTENT,
        ).apply { marginStart = dp(8) }
    }

    private fun row(text: String, selected: Boolean): TextView = label(text, 17, titleColor).apply {
        isFocusable = true
        isFocusableInTouchMode = true
        gravity = Gravity.CENTER_VERTICAL
        setPadding(dp(14), dp(12), dp(14), dp(12))
        background = if (selected) shaped(focusFill, 10, 3, focusRing) else stateful(10, Color.TRANSPARENT)
    }

    private fun present(dialog: Dialog, card: LinearLayout, dismissible: Boolean): Dialog {
        dialog.setContentView(card)
        dialog.setCanceledOnTouchOutside(dismissible)
        dialog.setCancelable(dismissible)
        dialog.window?.apply {
            setBackgroundDrawable(ColorDrawable(Color.TRANSPARENT))
            val screen = activity.resources.displayMetrics.widthPixels
            setLayout(minOf(dp(620), maxOf(dp(340), (screen * 0.52).toInt())), ViewGroup.LayoutParams.WRAP_CONTENT)
            setDimAmount(0.6f)
        }
        dialog.show()
        return dialog
    }

    /** A card with a title, a message and up to two actions. */
    fun message(
        title: String,
        body: String,
        primary: String? = null,
        onPrimary: (() -> Unit)? = null,
        secondary: String? = null,
        onSecondary: (() -> Unit)? = null,
        dismissible: Boolean = true,
        onDismissed: (() -> Unit)? = null,
    ): Dialog {
        val card = card().apply { isFocusable = false }
        card.addView(label(title, 21, titleColor, bold = true))
        if (body.isNotEmpty()) {
            card.addView(label(body, 15, bodyColor).apply { setPadding(0, dp(14), 0, 0) })
        }
        val actions = LinearLayout(activity).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.END
            setPadding(0, dp(20), 0, 0)
        }
        val dialog = Dialog(activity)
        var handled = false
        secondary?.let {
            actions.addView(
                button(it, filled = false) {
                    handled = true
                    dialog.dismiss()
                    onSecondary?.invoke()
                },
            )
        }
        primary?.let {
            actions.addView(
                button(it, filled = true) {
                    handled = true
                    dialog.dismiss()
                    onPrimary?.invoke()
                },
            )
        }
        card.addView(actions)
        // A dismissed dialog must still answer the caller, otherwise the button
        // that opened it would stay disabled.
        dialog.setOnDismissListener { if (!handled) onDismissed?.invoke() }
        val presented = present(dialog, card, dismissible)
        if (actions.childCount > 0) {
            presented.setOnShowListener { actions.getChildAt(actions.childCount - 1).requestFocus() }
        }
        return presented
    }

    /**
     * A vertical list. Every row is focusable and carries the LiteTV focus ring,
     * so a remote can drive it without any pointer.
     */
    fun list(
        title: String,
        items: List<String>,
        selected: Int = -1,
        emptyMessage: String? = null,
        cancelLabel: String? = null,
        onChoose: (Int) -> Unit,
        onCancel: (() -> Unit)? = null,
    ): Dialog {
        val card = card().apply { isFocusable = false }
        card.addView(label(title, 21, titleColor, bold = true))
        val dialog = Dialog(activity)
        val rows = mutableListOf<TextView>()
        var handled = false
        if (items.isEmpty()) {
            card.addView(label(emptyMessage ?: title, 15, bodyColor).apply { setPadding(0, dp(14), 0, 0) })
        } else {
            val column = LinearLayout(activity).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(0, dp(8), 0, 0)
            }
            items.forEachIndexed { index, text ->
                val view = row(text, index == selected).apply {
                    setOnClickListener {
                        handled = true
                        dialog.dismiss()
                        onChoose(index)
                    }
                }
                rows.add(view)
                column.addView(
                    view,
                    LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT),
                )
            }
            card.addView(
                ScrollView(activity).apply {
                    isFillViewport = false
                    addView(
                        column,
                        ViewGroup.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT),
                    )
                },
                LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(320)).apply { topMargin = dp(6) },
            )
        }
        if (cancelLabel != null) {
            val actions = LinearLayout(activity).apply {
                orientation = LinearLayout.HORIZONTAL
                gravity = Gravity.END
                setPadding(0, dp(16), 0, 0)
            }
            actions.addView(button(cancelLabel, filled = false) { handled = true; dialog.dismiss(); onCancel?.invoke() })
            card.addView(actions)
        }
        dialog.setOnDismissListener { if (!handled) onCancel?.invoke() }
        val presented = present(dialog, card, onCancel != null)
        presented.setOnShowListener { (rows.getOrNull(selected) ?: rows.firstOrNull())?.requestFocus() }
        return presented
    }

    /** A row of actions for the player, styled like the launcher buttons. */
    fun controls(labels: List<String>, onChoose: (Int) -> Unit): LinearLayout =
        LinearLayout(activity).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
            labels.forEachIndexed { index, text -> addView(button(text, filled = index == 0) { onChoose(index) }) }
        }
}
