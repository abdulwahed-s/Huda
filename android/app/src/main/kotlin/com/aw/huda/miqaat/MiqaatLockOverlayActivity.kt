package com.aw.huda.miqaat

import android.animation.ValueAnimator
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.res.ColorStateList
import android.graphics.Color
import android.graphics.Outline
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.LayerDrawable
import android.graphics.drawable.RippleDrawable
import android.os.Build
import android.os.Bundle
import android.text.format.DateFormat
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.ViewOutlineProvider
import android.view.WindowManager
import android.view.animation.DecelerateInterpolator
import android.widget.Button
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.Space
import android.widget.TextView
import androidx.core.content.res.ResourcesCompat
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import com.aw.huda.R
import java.text.DateFormatSymbols
import java.util.Calendar
import java.util.Locale
import kotlin.math.max
import kotlin.math.min

/**
 * The screen over an app the user limited during a Miqaat window: "Light
 * behind the door" (owner's pick, 2026-12-11). Always night, in the palette
 * and language Huda sent ([MiqaatLockLook]). It names the app that's
 * resting, shows today's windows on the door's lintel and how much of the
 * goal is done (the door stands that far ajar), says when the window ends,
 * and offers Open Huda (this build of it) or the Home Screen.
 */
class MiqaatLockOverlayActivity : Activity() {
    private lateinit var look: MiqaatLockLook
    private val tone get() = look.colors
    private lateinit var door: MiqaatDoorView
    private lateinit var doorSpace: Space
    private lateinit var column: LinearLayout
    private lateinit var words: LinearLayout
    private lateinit var actions: LinearLayout
    private lateinit var open: Button
    private var insets = androidx.core.graphics.Insets.NONE
    private var swing: ValueAnimator? = null
    private var target = 1f

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val prefs = getSharedPreferences(MiqaatLockAccessibilityService.PREFS_NAME, Context.MODE_PRIVATE)
        look = MiqaatLockLook.parse(prefs.getString(MiqaatLockLook.KEY, null))
        if (Build.VERSION.SDK_INT >= 27) { setShowWhenLocked(true); setTurnScreenOn(true) }
        else @Suppress("DEPRECATION") window.addFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        WindowCompat.setDecorFitsSystemWindows(window, false)
        @Suppress("DEPRECATION") window.statusBarColor = Color.TRANSPARENT
        @Suppress("DEPRECATION") window.navigationBarColor = Color.TRANSPARENT
        if (Build.VERSION.SDK_INT >= 29) window.isNavigationBarContrastEnforced = false
        WindowInsetsControllerCompat(window, window.decorView).apply {
            isAppearanceLightStatusBars = false; isAppearanceLightNavigationBars = false
        }
        setContentView(build(state(prefs)))
    }

    override fun onStart() {
        super.onStart()
        // The doors swing to where the goal has them, once; still when animations are off.
        if (Build.VERSION.SDK_INT >= 26 && !ValueAnimator.areAnimatorsEnabled()) return
        swing?.cancel()
        swing = ValueAnimator.ofFloat(min(1f, target + .35f), target).apply {
            duration = 900; interpolator = DecelerateInterpolator(1.6f)
            addUpdateListener { door.closed = it.animatedValue as Float }
            start()
        }
    }
    override fun onStop() { swing?.cancel(); door.closed = target; super.onStop() }

    /** What the screen says, from the service's extras and the progress Huda last reported. */
    private class State(val app: String, val windowEnd: Int?, val goal: Int, val spentSeconds: Int,
        val windows: Int, val done: Int, val endsFirst: Boolean)

    private fun state(prefs: android.content.SharedPreferences): State {
        val pkg = intent.getStringExtra("package_name")
        val app = pkg?.let { runCatching { packageManager.getApplicationLabel(packageManager.getApplicationInfo(it, 0)).toString() }.getOrNull() }
            ?: pkg ?: ""
        val goal = intent.getIntExtra("goal_duration", 10).coerceAtLeast(1)
        val slot = intent.getStringExtra("slot_id")
        val end = intent.getIntExtra("slot_end", -1).takeIf { it >= 0 }
        val today = android.icu.text.SimpleDateFormat("yyyy-MM-dd", Locale.US).format(java.util.Date())
        val progress = MiqaatProgress.parse(prefs.getString(MiqaatProgress.KEY, null))
            ?.takeIf { it.slotId == slot && it.date == today }
        val spent = (progress?.seconds ?: 0).coerceIn(0, goal * 60)
        val leftMinutes = (goal * 60 - spent + 59) / 60
        val now = Calendar.getInstance().let { it.get(Calendar.HOUR_OF_DAY) * 60 + it.get(Calendar.MINUTE) }
        val untilEnd = end?.let { ((it - now) % 1440 + 1440) % 1440 }
        return State(app, end, goal, spent, intent.getIntExtra("windows_today", 1), intent.getIntExtra("windows_done", 0),
            untilEnd != null && untilEnd < leftMinutes)
    }

    private val density get() = resources.displayMetrics.density
    private fun dp(value: Number) = (value.toFloat() * density).toInt()
    private val screen get() = resources.configuration
    private val landscape get() = screen.screenWidthDp > screen.screenHeightDp
    private val compact get() = landscape || screen.screenHeightDp < 600
    private val rtl get() = look.language?.let { look.rtl } ?: (resources.configuration.layoutDirection == View.LAYOUT_DIRECTION_RTL)
    private val amiri by lazy { runCatching { ResourcesCompat.getFont(this, R.font.amiri) }.getOrNull() ?: Typeface.SERIF }
    private val amiriBold by lazy { runCatching { ResourcesCompat.getFont(this, R.font.amiri_bold) }.getOrNull() ?: Typeface.create(amiri, Typeface.BOLD) }
    private fun label(size: Float, color: Int, bold: Boolean = false) = TextView(this).apply {
        setTextSize(TypedValue.COMPLEX_UNIT_SP, size); gravity = Gravity.CENTER
        setTextColor(color); typeface = if (bold) amiriBold else amiri; includeFontPadding = false
        if (look.digits == "urdu") textLocale = Locale.forLanguageTag("ur")
    }

    private fun clock(minutes: Int): String {
        val symbols = DateFormatSymbols.getInstance()
        return look.clock(minutes, DateFormat.is24HourFormat(this), symbols.amPmStrings[0], symbols.amPmStrings[1], "{time} {period}")
    }

    private fun build(s: State): View {
        val direction = if (rtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
        fun column(gravity: Int) = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL; this.gravity = gravity or Gravity.CENTER_HORIZONTAL; layoutDirection = direction
        }
        fun LinearLayout.add(view: View, top: Number = 0, width: Int = -1, height: Int = -2) =
            addView(view, LinearLayout.LayoutParams(width, height).apply { topMargin = dp(top) })
        val digits = { text: String -> look.digits(text) }
        val end = s.windowEnd?.let { clock(it) }
        val spent = s.spentSeconds / 60
        val left = (s.goal * 60 - s.spentSeconds + 59) / 60

        target = 1f - .7f * (s.spentSeconds / (s.goal * 60f)).coerceIn(0f, 1f)
        door = MiqaatDoorView(this, tone).also {
            it.rtl = rtl; it.windows = s.windows; it.done = s.done
            it.progress = (s.spentSeconds / (s.goal * 60f)).coerceIn(0f, 1f); it.closed = target
        }

        words = column(Gravity.CENTER_VERTICAL)
        if (end != null) words.add(label(if (rtl) 14f else 11.5f, tone.gilt, bold = true).apply {
            if (!rtl) {
                // Capitals by the app language's rules: the Turkish "i" becomes "İ".
                if (look.digits != "urdu") look.language?.let { textLocale = Locale.forLanguageTag(it) }
                letterSpacing = 0.19f; isAllCaps = true
            }
            text = look.string("until")?.replace("{time}", end) ?: getString(R.string.miqaat_lock_until, end)
        })
        words.add(label(if (compact) 24f else 28f, tone.ink, bold = rtl).apply {
            text = look.string("resting")?.replace("{app}", s.app) ?: getString(R.string.miqaat_lock_resting, s.app)
            maxLines = 3
            ViewCompat.setAccessibilityHeading(this, true)
        }, top = if (compact) 4 else 8)
        words.add(label(if (compact) 14.5f else 15.5f, withAlpha(tone.ink, .74f)).apply {
            setLineSpacing(0f, 1.05f)
            text = if (s.endsFirst && end != null)
                look.string("windowEnds")?.replace("{time}", end) ?: getString(R.string.miqaat_lock_window_ends, end)
            else (look.string("progress") ?: getString(R.string.miqaat_lock_progress, "{done}", "{goal}", "{left}"))
                .replace("{done}", digits("$spent")).replace("{goal}", digits("${s.goal}")).replace("{left}", digits("$left"))
        }, top = if (compact) 6 else 10)

        // In landscape the two buttons sit side by side, so both stay above the fold.
        actions = column(Gravity.BOTTOM).apply {
            if (landscape) { orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL }
        }
        open = Button(this).apply {
            text = look.string("open") ?: getString(R.string.miqaat_lock_open_huda)
            isAllCaps = false; stateListAnimator = null; minHeight = dp(56); minimumHeight = dp(56)
            setPadding(dp(16), 0, dp(16), 0); includeFontPadding = false
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 17f); typeface = amiriBold; setTextColor(tone.ink)
            val face = GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM, intArrayOf(tone.lit, tone.litEnd)).apply {
                cornerRadius = dp(12).toFloat(); setStroke(max(1, dp(1)), withAlpha(tone.ink, .1f))
            }
            val mask = GradientDrawable().apply { cornerRadius = dp(12).toFloat(); setColor(Color.WHITE) }
            background = RippleDrawable(ColorStateList.valueOf(withAlpha(tone.ink, .18f)),
                LayerDrawable(arrayOf(face, MiqaatEngravingDrawable(withAlpha(tone.ink, .22f), max(1f, density), rtl))), mask)
            outlineProvider = object : ViewOutlineProvider() {
                override fun getOutline(view: View, outline: Outline) = outline.setRoundRect(0, 0, view.width, view.height, dp(12).toFloat())
            }
            clipToOutline = true
            setOnClickListener { openHuda() }
        }
        if (landscape) actions.addView(open, LinearLayout.LayoutParams(0, dp(56), 1f))
        else actions.add(open, width = dp(420), height = dp(56))
        val home = Button(this, null, android.R.attr.borderlessButtonStyle).apply {
            text = look.string("home") ?: getString(R.string.miqaat_lock_go_back)
            isAllCaps = false; minHeight = dp(48); minimumHeight = dp(48)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f); typeface = amiriBold; setTextColor(withAlpha(tone.ink, .82f))
            setOnClickListener { goHome() }
        }
        if (landscape) actions.addView(home, LinearLayout.LayoutParams(-2, -2).apply { marginStart = dp(8) })
        else actions.add(home, top = 6, width = -2)

        doorSpace = Space(this)
        val content: View = if (landscape) {
            LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL; layoutDirection = direction
                addView(doorSpace, LinearLayout.LayoutParams(0, -1))
                addView(ScrollView(this@MiqaatLockOverlayActivity).apply {
                    isFillViewport = true; isVerticalScrollBarEnabled = false
                    column = column(Gravity.CENTER_VERTICAL).apply {
                        setPadding(dp(16), dp(8), dp(16), dp(8))
                        addView(words, LinearLayout.LayoutParams(-1, -2))
                        addView(actions, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(14) })
                    }
                    addView(column)
                }, LinearLayout.LayoutParams(0, -1, 1f))
            }
        } else {
            column = column(Gravity.TOP).apply {
                addView(doorSpace, LinearLayout.LayoutParams(-1, 0))
                addView(words, LinearLayout.LayoutParams(-1, -2))
                addView(Space(this@MiqaatLockOverlayActivity), LinearLayout.LayoutParams(-1, 0, 1f).apply { topMargin = dp(8) })
                addView(actions, LinearLayout.LayoutParams(-1, -2))
            }
            ScrollView(this).apply { isFillViewport = true; isVerticalScrollBarEnabled = false; addView(column) }
        }
        val root = object : FrameLayout(this) {
            override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
                place(MeasureSpec.getSize(widthMeasureSpec), MeasureSpec.getSize(heightMeasureSpec))
                super.onMeasure(widthMeasureSpec, heightMeasureSpec)
            }
        }
        root.background = GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM, intArrayOf(tone.top, tone.mid, tone.bottom))
        root.addView(door, FrameLayout.LayoutParams(-1, -1))
        root.addView(content, FrameLayout.LayoutParams(-1, -1))
        ViewCompat.setOnApplyWindowInsetsListener(content) { view, windowInsets ->
            insets = windowInsets.getInsets(WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.displayCutout())
            view.setPadding(insets.left, insets.top, insets.right, insets.bottom)
            root.requestLayout()
            windowInsets
        }
        ViewCompat.requestApplyInsets(content)
        return root
    }

    /** Places the door from the whole window; the words and buttons are measured so they always fit. */
    private fun place(width: Int, height: Int) {
        if (width == 0 || height == 0) return
        if (landscape) {
            val band = (width * .42f).toInt()
            val start = if (rtl) insets.right else insets.left
            doorSpace.layoutParams = doorSpace.layoutParams.apply { this.width = max(0, band - start) }
            val dw = min(dp(170).toFloat(), min(band * .6f, (height - insets.top - insets.bottom - dp(60)) * .78f))
            val x = if (rtl) width - band / 2f - dw / 2 else band / 2f - dw / 2
            door.place(x, (height - dw / .78f) / 2f - dp(20), dw)
            return
        }
        val cw = min(width - dp(56), dp(420))
        val side = max(0, (width - insets.left - insets.right - cw) / 2)
        column.setPadding(side, 0, side, dp(16))
        open.layoutParams = open.layoutParams.apply { this.width = cw }
        val spec = View.MeasureSpec.makeMeasureSpec(cw, View.MeasureSpec.EXACTLY)
        val free = View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED)
        words.measure(spec, free); actions.measure(spec, free)
        val need = words.measuredHeight + actions.measuredHeight + dp(8) + dp(16)
        // Room above the words, under the status bar: the door, its light on the floor, a little air.
        val room = height - insets.bottom - need - insets.top - dp(24)
        val floor = dp(40)
        val dw = max(dp(90).toFloat(), min(min(dp(230).toFloat(), width * .62f), (room - floor) * .78f))
        val dh = dw / .78f
        val top = insets.top + max(dp(16).toFloat(), (room - floor - dh) / 2f)
        doorSpace.layoutParams = doorSpace.layoutParams.apply { this.height = max(0, (top + dh + floor).toInt() - insets.top) }
        door.place((width - dw) / 2f, top, dw)
    }

    /** Opens this build of Huda (store or side-by-side), never a hard-coded package. */
    private fun openHuda() {
        packageManager.getLaunchIntentForPackage(applicationContext.packageName)?.let {
            it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(it)
        }
        finish()
    }

    private fun goHome() {
        startActivity(Intent(Intent.ACTION_MAIN).apply {
            addCategory(Intent.CATEGORY_HOME); flags = Intent.FLAG_ACTIVITY_NEW_TASK
        })
        finish()
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() { goHome() }
}
