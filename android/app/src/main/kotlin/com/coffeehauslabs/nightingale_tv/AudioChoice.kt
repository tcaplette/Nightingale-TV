package com.coffeehauslabs.nightingale_tv

import java.util.Locale

/**
 * The audio-tracks automatic choice (design D1, D3), the same rule as
 * lib/playback/audio_tracks.dart's chooseAudio. Both run the shared test
 * vectors in test/fixtures/audio_choice_cases.json (AudioChoiceTest).
 */
object AudioChoice {
    /** One audio track as the rule sees it: [position] among the file's
     *  audio tracks, and the flags as the file gave them. */
    data class Track(
        val position: Int,
        val language: String? = null,
        val title: String? = null,
        val isDefault: Boolean = false,
        val commentaryFlag: Boolean = false,
        val descriptionFlag: Boolean = false,
    ) {
        val normalized: String? = normalizeLanguage(language)
        val isDescription: Boolean = descriptionFlag || isDescriptionTitle(title)
        val isCommentary: Boolean = !isDescription && (commentaryFlag || isCommentaryTitle(title))
        val isRegular: Boolean get() = !isCommentary && !isDescription
    }

    /** A per-program pick: a position, and its language to match by when the
     *  list is in another order. */
    data class Pick(val position: Int, val language: String?)

    /** What the Dart side sends (AudioRule.toJson). */
    data class Rule(val preferred: String? = null, val description: Boolean = false, val picked: Pick? = null) {
        companion object {
            fun from(map: Map<String, Any?>?): Rule {
                if (map == null) return Rule()
                @Suppress("UNCHECKED_CAST")
                val pick = map["picked"] as? Map<String, Any?>
                return Rule(
                    preferred = map["preferred"] as? String,
                    description = map["description"] == true,
                    picked = pick?.let { Pick((it["position"] as Number).toInt(), it["language"] as? String) },
                )
            }
        }
    }

    /** The track [rule] opens [tracks] on; null when there are none. */
    fun choose(tracks: List<Track>, rule: Rule): Track? {
        if (tracks.isEmpty()) return null
        rule.picked?.let { pick -> match(tracks, pick)?.let { return it } }
        val want = normalizeLanguage(rule.preferred)
        fun best(ts: List<Track>): Track? = ts.firstOrNull { it.isDefault } ?: ts.firstOrNull()
        if (rule.description) {
            val described = tracks.filter { it.isDescription }
            val found = (if (want == null) null else best(described.filter { it.normalized == want })) ?: best(described)
            if (found != null) return found
        }
        val regular = tracks.filter { it.isRegular }
        val pool = regular.ifEmpty { tracks }
        if (want != null) best(pool.filter { it.normalized == want })?.let { return it }
        return best(pool)
    }

    /** By position, unless that track is in another known language. */
    fun match(tracks: List<Track>, pick: Pick): Track? {
        val at = tracks.firstOrNull { it.position == pick.position }
        val language = normalizeLanguage(pick.language)
        if (at != null && (language == null || at.normalized == null || at.normalized == language)) return at
        if (language != null) tracks.firstOrNull { it.normalized == language }?.let { return it }
        return at
    }

    /** Lower case words naming commentary (the Dart commentaryWords). */
    val commentaryWords = listOf(
        "commentary", "commentaries", "kommentar", "commentaire", "comentario", "comentário", "commento",
        "コメンタリー", "评论", "評論", "评述", "評述",
    )

    /** Lower case words naming audio description (the Dart descriptionWords). */
    val descriptionWords = listOf(
        "audio description", "audio-description", "audiodescription", "description audio", "descriptive",
        "described video", "video described", "visually impaired", "audio described",
        "audiodeskription", "audio-deskription", "hörfilm", "hoerfilm", "bildbeschreibung",
        "audiodescripción", "audiodescripcion", "audio descripción", "audio descripcion", "descripción de audio",
        "audiodescrizione", "audio descrizione", "audiodescrição", "audiodescricao", "audio descrição",
        "音声解説", "解説放送", "口述影像", "音频描述", "音訊描述", "口述音轨", "口述音軌",
    )

    private val wholeWord = Regex("\\b(ad|dvs)\\b", RegexOption.IGNORE_CASE)

    fun isCommentaryTitle(title: String?): Boolean {
        val t = title?.lowercase(Locale.ROOT) ?: return false
        return commentaryWords.any { t.contains(it) }
    }

    fun isDescriptionTitle(title: String?): Boolean {
        val t = title?.lowercase(Locale.ROOT) ?: return false
        return descriptionWords.any { t.contains(it) } || wholeWord.containsMatchIn(title)
    }

    /** Codes that name no language. */
    private val none = setOf("", "und", "unk", "mis", "mul", "zxx", "xx", "none", "unknown")

    /** One code per language, so `en`, `eng`, `en-US`, `deu` and `ger` compare
     *  equal: the ISO 639-1 code where there is one, else the base code. */
    fun normalizeLanguage(code: String?): String? {
        val base = code?.trim()?.lowercase(Locale.ROOT)?.split('-', '_')?.firstOrNull() ?: return null
        if (base in none) return null
        if (base.length == 2) return base
        return threeToTwo[base] ?: base
    }

    /** ISO 639-2 (terminologic and bibliographic) to 639-1, from the JVM's own
     *  table, plus the bibliographic codes it doesn't list. */
    private val threeToTwo: Map<String, String> by lazy {
        val map = HashMap<String, String>()
        for (two in Locale.getISOLanguages()) {
            try {
                map[Locale(two).isO3Language] = two
            } catch (_: Exception) {
            }
        }
        map.putAll(
            mapOf(
                "alb" to "sq", "arm" to "hy", "baq" to "eu", "bur" to "my", "chi" to "zh", "cze" to "cs", "dut" to "nl",
                "fre" to "fr", "geo" to "ka", "ger" to "de", "gre" to "el", "ice" to "is", "mac" to "mk", "mao" to "mi",
                "may" to "ms", "per" to "fa", "rum" to "ro", "slo" to "sk", "tib" to "bo", "wel" to "cy",
            )
        )
        map
    }
}
