package com.aw.huda.prayer

import android.animation.ValueAnimator
import android.app.Activity
import android.content.*
import android.content.res.ColorStateList
import android.graphics.Color
import android.graphics.Outline
import android.graphics.Typeface
import android.graphics.drawable.*
import android.os.*
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.format.DateFormat
import android.text.style.AbsoluteSizeSpan
import android.text.style.ForegroundColorSpan
import android.util.TypedValue
import android.view.*
import android.view.animation.AccelerateDecelerateInterpolator
import android.widget.*
import androidx.core.content.res.ResourcesCompat
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import java.time.*
import java.util.Locale
import kotlin.math.max
import kotlin.math.min

/**
 * The Adhan alarm, "Lantern light" (owner's pick, 2026-12-11): always night,
 * the lantern's roses of light over the prayer's name, time and the adhan's
 * own words, then an honest status, a gilt rule for what's left, and Stop.
 *
 * Overview and Stop remain usable without a Flutter engine or first unlock:
 * the colours and words come from [AdhanAlarmLook], kept in device-protected
 * storage. The views are built once per Activity and bound again on every
 * runtime event; the one motion (the light breathing while the adhan plays)
 * stops when animations are off.
 */
class AdhanAlarmActivity : Activity() {
    private val runtime get() = PrayerNotificationRuntime.get(this)
    private var sessionId = ""
    private var locale = "en"
    private lateinit var look: AdhanAlarmLook
    private val tone get() = look.colors
    private lateinit var art: LanternLightView
    private lateinit var artSpace: Space
    private lateinit var column: LinearLayout
    private lateinit var words: LinearLayout
    private lateinit var actions: LinearLayout
    private var hadithFits = true
    private lateinit var stop: Button
    private lateinit var eyebrow: TextView
    private lateinit var title: TextView
    private lateinit var time: TextView
    private lateinit var call: TextView
    private lateinit var meaning: TextView
    private lateinit var hadith: TextView
    private lateinit var status: TextView
    private lateinit var rule: GiltRuleView
    private lateinit var remaining: TextView
    private lateinit var flipHint: TextView
    private var insets = androidx.core.graphics.Insets.NONE
    private var detailsFor: String? = null
    private var rowDate: String? = null
    private var reciterName: String? = null
    private var breathing: ValueAnimator? = null
    private var visible = false
    private val ticker = Handler(Looper.getMainLooper())
    private val progressTick = object : Runnable {
        override fun run() { updateProgress(); ticker.postDelayed(this, 500) }
    }
    private val observer: (Map<String, Any?>) -> Unit = { event ->
        if (event["type"] == "playbackEnded" && event["sessionId"] == sessionId) finish()
        else bind()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        sessionId = savedInstanceState?.getString("session") ?: intent.getStringExtra("session").orEmpty()
        if (Build.VERSION.SDK_INT >= 27) { setShowWhenLocked(true); setTurnScreenOn(true) }
        else @Suppress("DEPRECATION") window.addFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON)
        // Over the lock screen the phone sleeps again after a few seconds; stay lit while the adhan sounds.
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        wakeScreen()
        locale = if (sahur) runtime.sahur.settings.locale else runtime.livePolicy.values["localeCode"] as? String ?: "en"
        look = AdhanAlarmLook.parse(runtime.alarmLook, locale)
        WindowCompat.setDecorFitsSystemWindows(window, false)
        @Suppress("DEPRECATION") window.statusBarColor = Color.TRANSPARENT
        @Suppress("DEPRECATION") window.navigationBarColor = Color.TRANSPARENT
        if (Build.VERSION.SDK_INT >= 29) window.isNavigationBarContrastEnforced = false
        WindowInsetsControllerCompat(window, window.decorView).apply {
            isAppearanceLightStatusBars = false; isAppearanceLightNavigationBars = false
        }
        setContentView(build())
        runtime.subscribe(observer)
        bind()
    }
    /**
     * Some phones (EMUI on Android 10) show the alarm over the lock screen but
     * leave the screen off despite setTurnScreenOn. Wake it directly; the
     * keep-screen-on flag holds it after that.
     */
    private fun wakeScreen() {
        val power = getSystemService(PowerManager::class.java) ?: return
        if (power.isInteractive) return
        runCatching {
            @Suppress("DEPRECATION")
            power.newWakeLock(PowerManager.SCREEN_BRIGHT_WAKE_LOCK or PowerManager.ACQUIRE_CAUSES_WAKEUP, "Huda:AdhanScreen")
                .acquire(3_000L)
        }
    }
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent); setIntent(intent)
        sessionId = intent.getStringExtra("session").orEmpty(); bind()
    }
    override fun onStart() { super.onStart(); visible = true; bind(); ticker.post(progressTick) }
    override fun onStop() { visible = false; ticker.removeCallbacks(progressTick); breathe(false); super.onStop() }
    override fun onSaveInstanceState(outState: Bundle) { outState.putString("session", sessionId); super.onSaveInstanceState(outState) }
    override fun onDestroy() { runtime.unsubscribe(observer); ticker.removeCallbacksAndMessages(null); breathe(false); super.onDestroy() }

    private val sahur get() = runtime.liveSession?.prayer == "sahur"
    private val density get() = resources.displayMetrics.density
    private fun dp(value: Number) = (value.toFloat() * density).toInt()
    private val rtl get() = look.rtl
    private val screen get() = resources.configuration
    private val landscape get() = screen.screenWidthDp > screen.screenHeightDp
    /** Short or landscape: the art shrinks to a band and the hadith line goes. */
    private val compact get() = landscape || screen.screenHeightDp < 640
    /** Tablets and the open Fold: a centred, larger column. */
    private val scale get() = if (!landscape && screen.screenHeightDp > 900 && screen.screenWidthDp >= 600) 1.4f else 1f

    private fun font(name: String): Typeface? = runCatching {
        resources.getIdentifier(name, "font", packageName).takeIf { it != 0 }?.let { ResourcesCompat.getFont(this, it) }
    }.getOrNull()
    private val amiri by lazy { font("amiri") ?: Typeface.SERIF }
    private val amiriBold by lazy { font("amiri_bold") ?: Typeface.create(amiri, Typeface.BOLD) }
    private fun label(size: Float, color: Int, bold: Boolean = false) = TextView(this).apply {
        setTextSize(TypedValue.COMPLEX_UNIT_SP, size); gravity = Gravity.CENTER
        setTextColor(color); typeface = if (bold) amiriBold else amiri
        includeFontPadding = false
        if (look.digits == "urdu") textLocale = Locale.forLanguageTag("ur")
    }
    private fun lamp(fill: Int?, ring: Int?) = GradientDrawable().apply {
        shape = GradientDrawable.OVAL
        setColor(fill ?: Color.TRANSPARENT)
        if (ring != null) setStroke(max(1, dp(1.5f)), ring)
        setBounds(0, 0, dp(7), dp(7))
    }

    private fun build(): View {
        val strings = NativePrayerStrings.forLocale(locale)
        val k = scale
        val c = compact
        val direction = if (rtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
        fun column(gravity: Int) = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL; this.gravity = gravity or Gravity.CENTER_HORIZONTAL
            layoutDirection = direction
        }
        fun LinearLayout.add(view: View, top: Number = 0, width: Int = -1, height: Int = -2) =
            addView(view, LinearLayout.LayoutParams(width, height).apply { topMargin = dp(top) })

        art = LanternLightView(this, tone).also { it.rtl = rtl }

        // The words: date, the prayer and its time, the adhan's own call and its meaning, a hadith.
        words = column(Gravity.CENTER_VERTICAL)
        eyebrow = label(if (rtl) 14f * k else 11.5f * k, tone.gilt, bold = true).apply {
            if (!rtl) {
                // Capitals by the app language's rules: the Turkish "i" becomes "İ".
                if (look.digits != "urdu") textLocale = Locale.forLanguageTag(locale.replace('_', '-'))
                letterSpacing = 0.19f; isAllCaps = true
            }
        }
        words.add(eyebrow)
        title = label((if (c) 44f else 58f) * k, tone.ink, bold = rtl).apply {
            setLineSpacing(0f, 1.05f); maxLines = 2
            ViewCompat.setAccessibilityHeading(this, true)
        }
        words.add(title, top = 6)
        time = label((if (c) 28f else 36f) * k, withAlpha(tone.ink, .92f)).apply { visibility = View.GONE }
        // Amiri's tall line box leaves air under the name; the time sits closer.
        words.add(time, top = -6 * k)
        call = label((if (c) 22f else 26f) * k, tone.gilt).apply {
            textDirection = View.TEXT_DIRECTION_RTL; textLocale = Locale.forLanguageTag("ar")
            setLineSpacing(0f, 1.25f)
        }
        words.add(call, top = if (c) 6 else 12)
        meaning = label(13.5f * k, withAlpha(tone.ink, .62f)).apply { setTypeface(amiri, Typeface.ITALIC) }
        words.add(meaning)
        hadith = label(13f * k, withAlpha(tone.ink, .58f)).apply { setLineSpacing(0f, 1.3f) }
        words.add(hadith, top = 10)

        // The actions: what's playing, what's left, Stop, and the quiet ways out.
        actions = column(Gravity.BOTTOM)
        status = label(13.5f * k, withAlpha(tone.ink, .7f)).apply {
            setLineSpacing(0f, 1.25f); compoundDrawablePadding = dp(8)
        }
        actions.add(status)
        rule = GiltRuleView(this, tone).also { it.rtl = rtl }
        actions.add(rule, top = 10, width = dp(240 * k), height = dp(14))
        remaining = label(12.5f * k, withAlpha(tone.ink, .5f)).apply { importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO }
        actions.add(remaining, top = 2)
        val stopHeight = dp((if (c) 56 else 64) * k)
        stop = Button(this).apply {
            text = if (sahur) runtime.sahur.settings.stop else strings.stop
            isAllCaps = false; minHeight = stopHeight; minimumHeight = stopHeight; stateListAnimator = null
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 20f * k); typeface = amiriBold
            // Amiri's line box is tall; the default button padding would clip it at 56 dp.
            setPadding(dp(16), 0, dp(16), 0); includeFontPadding = false
            setTextColor(tone.ink)
            val face = GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM, intArrayOf(tone.lit, tone.litEnd)).apply {
                cornerRadius = dp(16).toFloat(); setStroke(max(1, dp(1)), withAlpha(tone.ink, .1f))
            }
            val mask = GradientDrawable().apply { cornerRadius = dp(16).toFloat(); setColor(Color.WHITE) }
            background = RippleDrawable(ColorStateList.valueOf(withAlpha(tone.ink, .18f)),
                LayerDrawable(arrayOf(face, EngravingDrawable(withAlpha(tone.ink, .22f), max(1f, density), rtl))), mask)
            outlineProvider = object : ViewOutlineProvider() {
                override fun getOutline(view: View, outline: Outline) = outline.setRoundRect(0, 0, view.width, view.height, dp(16).toFloat())
            }
            clipToOutline = true
            elevation = dp(6).toFloat()
            if (Build.VERSION.SDK_INT >= 28) { outlineSpotShadowColor = tone.glow; outlineAmbientShadowColor = tone.glow }
            setOnClickListener {
                performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
                runtime.playback.stop(sessionId)
                if (runtime.liveSession?.id != sessionId) finish()
            }
        }
        actions.add(stop, top = if (c) 10 else 16, width = dp(420 * k), height = stopHeight)
        flipHint = label(13.5f * k, withAlpha(tone.ink, .55f)).apply { text = strings.flipHint; visibility = View.GONE }
        actions.add(flipHint, top = 12)
        runtime.liveSession?.takeIf { it.id == sessionId && it.prayer != "sahur" }?.let { session ->
            runtime.notifications.launch(session.occurrenceId, session.id)?.let { navigation ->
                actions.add(Button(this, null, android.R.attr.borderlessButtonStyle).apply {
                    text = strings.open; isAllCaps = false; minHeight = dp(48); minimumHeight = dp(48)
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f * k); typeface = amiriBold
                    setTextColor(withAlpha(tone.ink, .82f))
                    setOnClickListener { navigation.send(); finish() }
                }, top = if (landscape) 0 else 2, width = -2)
            }
        }
        if (c) hadith.visibility = View.GONE

        artSpace = Space(this)
        val content: View = if (landscape) {
            fun scroll(child: View) = ScrollView(this).apply { isFillViewport = true; isVerticalScrollBarEnabled = false; addView(child) }
            LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL; layoutDirection = direction
                addView(artSpace, LinearLayout.LayoutParams(0, -1))
                addView(scroll(words.apply { setPadding(dp(16), 0, dp(16), 0) }), LinearLayout.LayoutParams(0, -1, 1f))
                addView(scroll(actions.apply { setPadding(dp(16), 0, dp(16), dp(8)) }), LinearLayout.LayoutParams(0, -1, 1f))
            }
        } else {
            column = column(Gravity.TOP).apply {
                addView(artSpace, LinearLayout.LayoutParams(-1, 0))
                addView(words, LinearLayout.LayoutParams(-1, -2))
                addView(Space(this@AdhanAlarmActivity), LinearLayout.LayoutParams(-1, 0, 1f).apply { topMargin = dp(8) })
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
        root.addView(art, FrameLayout.LayoutParams(-1, -1))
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

    /**
     * Places the light and sizes the space above the words, from the whole
     * window (the light shines behind the status bar, as in the mockups):
     * portrait puts it in a band at the top, landscape in the start third.
     */
    private fun place(width: Int, height: Int) {
        if (width == 0 || height == 0) return
        if (landscape) {
            val artW = (width * .3f).toInt()
            val startInset = if (rtl) insets.right else insets.left
            artSpace.layoutParams = artSpace.layoutParams.apply { this.width = max(0, artW - startInset) }
            val half = (width - insets.left - insets.right - max(0, artW - startInset)) / 2 - dp(32)
            stop.layoutParams = stop.layoutParams.apply { this.width = min(dp(420), half) }
            art.place(if (rtl) width - artW / 2f else artW / 2f, height * .52f, min(artW, height) * .27f)
            return
        }
        val tall = scale > 1f
        val box = if (tall) min(height - dp(60), dp(1000)) else height
        val top = if (tall) (height - box) / 2 else 0
        val cw = min(width - dp(48), dp(460 * scale))
        val side = max(0, (width - insets.left - insets.right - cw) / 2)
        val bottom = if (tall) top + dp(24) else dp(16)
        column.setPadding(side, 0, side, bottom)
        stop.layoutParams = stop.layoutParams.apply { this.width = min(dp(420 * scale), cw) }
        // Measure the words and actions; the light gives up height before any words do,
        // and the hadith line goes only if the band at its smallest still doesn't fit.
        val preferred = if (compact) min(dp(170).toFloat(), box * .26f) else min(dp(340).toFloat(), box * .4f)
        fun spare(): Float {
            val spec = View.MeasureSpec.makeMeasureSpec(cw, View.MeasureSpec.EXACTLY)
            val free = View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED)
            words.measure(spec, free); actions.measure(spec, free)
            val need = words.measuredHeight + actions.measuredHeight + dp(8) + bottom
            return (height - insets.bottom - need - top).toFloat()
        }
        var artH = min(preferred, spare())
        val least = dp(if (compact) 96 else 120).toFloat()
        if (artH < least && hadith.visibility == View.VISIBLE) {
            hadithFits = false; hadith.visibility = View.GONE
            artH = min(preferred, spare())
        }
        artH = max(artH, min(least, preferred))
        artSpace.layoutParams = artSpace.layoutParams.apply { this.height = max(0, (top + artH).toInt() - insets.top) }
        art.place(width / 2f, top + artH * .56f, min(width.toFloat(), artH) * .29f)
    }

    private fun bind() {
        val session = runtime.liveSession
        if (session == null || session.id != sessionId) { finish(); return }
        val strings = NativePrayerStrings.forLocale(locale)
        val playing = session.phase == "playing"
        val isSahur = session.prayer == "sahur"
        val date = rowDate ?: Instant.ofEpochMilli(session.scheduledUtcMillis).atZone(ZoneId.systemDefault()).toLocalDate().toString()
        title.text = if (isSahur) runtime.sahur.settings.title else look.prayerName(session.prayer, date)
        art.current = if (isSahur) 0 else PrayerRules.prayers.indexOf(session.prayer)
        if (!session.automatic) eyebrow.text = NativePrayerStrings.labels(locale).preview
        else if (eyebrow.text.isNullOrEmpty()) eyebrow.text = runCatching { look.eyebrow(LocalDate.parse(date)) }.getOrDefault("")
        call.visibility = if (isSahur) View.GONE else View.VISIBLE
        call.text = look.call(session.prayer)
        val gloss = if (isSahur) null else look.callMeaning(session.prayer)
        meaning.text = gloss.orEmpty(); meaning.visibility = if (gloss == null) View.GONE else View.VISIBLE
        if (!compact && !isSahur && hadithFits) {
            hadith.text = SpannableStringBuilder(look.line).append(' ').apply {
                val at = length; append(look.source)
                setSpan(ForegroundColorSpan(withAlpha(tone.gilt, .85f)), at, length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
            }
        } else hadith.visibility = View.GONE

        // Honest status: preparing, what's actually playing, or why the chosen recording isn't.
        val chosen = runtime.effective(session.prayer).reciterId
        val missing = playing && !isSahur && session.reciterId != chosen && chosen != "huda-default"
        when {
            isSahur -> { status.text = runtime.sahur.settings.body; status.setCompoundDrawablesRelative(null, null, null, null) }
            !playing -> {
                status.text = strings.preparing
                status.setCompoundDrawablesRelative(lamp(tone.gilt, null), null, null, null)
                status.setTextColor(withAlpha(tone.ink, .8f))
            }
            missing -> {
                status.text = look.recordingMissing
                status.setCompoundDrawablesRelative(lamp(null, withAlpha(tone.ink, .55f)), null, null, null)
                status.setTextColor(withAlpha(tone.ink, .85f))
            }
            else -> {
                status.text = listOfNotNull(reciterName, NativePrayerStrings.mode(locale, session.mode)).joinToString(look.separator)
                status.setCompoundDrawablesRelative(null, null, null, null)
                status.setTextColor(withAlpha(tone.ink, .7f))
            }
        }
        val policy = runtime.effective(session.prayer)
        flipHint.visibility = if (session.automatic && policy.flip && !landscape) View.VISIBLE else View.GONE
        breathe(playing && visible)
        updateProgress()
        val key = "${session.id}:${session.reciterId}"
        if (detailsFor != key) { detailsFor = key; loadDetails(session) }
    }

    /** The row and reciter name come from storage, off the main thread, once per session and recording. */
    private fun loadDetails(session: SessionData) {
        runtime.delivery.execute {
            val row = runCatching { runtime.ownedRows().firstOrNull { it.id == session.occurrenceId } }.getOrNull()
            val asset = runCatching { runtime.audio.asset(session.reciterId,
                runtime.effective(session.prayer).version, if (session.mode == "short") "short" else "full") }.getOrNull()
            val name = if (session.reciterId == "huda-default") look.huda else
                (if (locale.startsWith("ar")) asset?.nameArabic else asset?.nameEnglish)
            runtime.main.post {
                if (isFinishing || runtime.liveSession?.id != sessionId) return@post
                reciterName = name
                val zoned = row?.let { runCatching { Instant.ofEpochMilli(it.utcMillis).atZone(ZoneId.of(it.timeZone)) }.getOrNull() }
                if (zoned != null) {
                    // The stored date is at the prayer location; it settles Friday's Jumu'ah and the eyebrow.
                    rowDate = row.localDate.ifEmpty { zoned.toLocalDate().toString() }
                    if (runtime.liveSession?.automatic == true) eyebrow.text = look.eyebrow(LocalDate.parse(rowDate))
                    val clock = look.clock(zoned, DateFormat.is24HourFormat(this))
                    time.text = SpannableStringBuilder().apply {
                        fun period() { clock.period?.let { p ->
                            val at = length; append(p)
                            setSpan(AbsoluteSizeSpan((15 * scale).toInt(), true), at, length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                            setSpan(ForegroundColorSpan(withAlpha(tone.ink, .7f)), at, length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                        } }
                        if (clock.periodFirst) { period(); append('\u00A0') }
                        append(clock.time)
                        if (!clock.periodFirst && clock.period != null) { append('\u00A0'); period() }
                    }
                    time.visibility = View.VISIBLE
                }
                bind()
            }
        }
    }

    private fun updateProgress() {
        val session = runtime.liveSession?.takeIf { it.id == sessionId } ?: return
        val limit = session.limitMillis?.takeIf { it > 0 }
        if (session.phase != "playing" || limit == null || session.prayer == "sahur") {
            rule.visibility = View.GONE; remaining.visibility = View.GONE; return
        }
        val elapsed = (SystemClock.elapsedRealtime() - session.startedElapsedMillis).coerceIn(0L, limit)
        rule.visibility = View.VISIBLE; remaining.visibility = View.VISIBLE
        rule.fraction = elapsed.toFloat() / limit
        val left = (limit - elapsed + 999) / 1000
        remaining.text = look.left(look.digits(String.format(Locale.ROOT, "%d:%02d", left / 60, left % 60)))
    }

    /** The light breathes slowly while the adhan plays; nothing moves when animations are off. */
    private fun breathe(on: Boolean) {
        if (on == (breathing != null)) return
        breathing?.cancel(); breathing = null
        art.alpha = 1f
        if (!on || !animatorsEnabled()) return
        breathing = ValueAnimator.ofFloat(1f, .78f).apply {
            duration = 3000; repeatMode = ValueAnimator.REVERSE; repeatCount = ValueAnimator.INFINITE
            interpolator = AccelerateDecelerateInterpolator()
            addUpdateListener { art.alpha = it.animatedValue as Float }
            start()
        }
    }

    /** Battery saver and "Remove animations" set the duration scale to zero. */
    private fun animatorsEnabled() = Build.VERSION.SDK_INT < 26 || ValueAnimator.areAnimatorsEnabled()
}
