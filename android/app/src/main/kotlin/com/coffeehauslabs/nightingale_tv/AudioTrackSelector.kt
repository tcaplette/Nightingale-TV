package com.coffeehauslabs.nightingale_tv

import android.content.Context
import android.util.Pair
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.Format
import androidx.media3.common.MediaItem
import androidx.media3.common.Timeline
import androidx.media3.common.TrackSelectionParameters
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.RendererCapabilities
import androidx.media3.exoplayer.source.MediaSource
import androidx.media3.exoplayer.source.TrackGroupArray
import androidx.media3.exoplayer.trackselection.DefaultTrackSelector
import androidx.media3.exoplayer.trackselection.ExoTrackSelection
import androidx.media3.exoplayer.trackselection.MappingTrackSelector
import androidx.media3.exoplayer.trackselection.TrackSelector
import androidx.media3.exoplayer.trackselection.TrackSelectorResult
import androidx.media3.exoplayer.upstream.BandwidthMeter

/** An item's audio rule (audio-tracks D3), carried as its MediaItem's tag so
 *  the queued item gets its own at selection time. [setAudio] changes it in
 *  place for the item playing. */
class AudioSlot(@Volatile var rule: AudioChoice.Rule)

/** [DefaultTrackSelector] with the app's audio rule in place of its own audio
 *  choice. [rule] is the rule of the period being selected, set by
 *  [AudioTrackSelector] around each selection. */
@UnstableApi
class RuleTrackSelector(context: Context) : DefaultTrackSelector(context) {
    var rule: AudioChoice.Rule? = null

    override fun selectAudioTrack(
        mappedTrackInfo: MappingTrackSelector.MappedTrackInfo,
        rendererFormatSupports: Array<Array<IntArray>>,
        rendererMixedMimeTypeAdaptationSupports: IntArray,
        params: Parameters,
    ): Pair<ExoTrackSelection.Definition, Int>? {
        val rule = rule
        val fallback = { super.selectAudioTrack(mappedTrackInfo, rendererFormatSupports, rendererMixedMimeTypeAdaptationSupports, params) }
        if (rule == null || params.disabledTrackTypes.contains(C.TRACK_TYPE_AUDIO)) return fallback()
        // Every audio group in the file's order, each with its first track the
        // device plays (an unplayable one keeps its position but can't be chosen).
        data class Candidate(val track: AudioChoice.Track, val renderer: Int, val group: Int, val index: Int)
        val candidates = mutableListOf<Candidate>()
        var position = 0
        for (renderer in 0 until mappedTrackInfo.rendererCount) {
            if (mappedTrackInfo.getRendererType(renderer) != C.TRACK_TYPE_AUDIO) continue
            val groups = mappedTrackInfo.getTrackGroups(renderer)
            for (g in 0 until groups.length) {
                val group = groups[g]
                val playable = (0 until group.length).firstOrNull {
                    RendererCapabilities.getFormatSupport(rendererFormatSupports[renderer][g][it]) == C.FORMAT_HANDLED
                }
                if (playable != null) candidates.add(Candidate(trackOf(group.getFormat(playable), position), renderer, g, playable))
                position++
            }
        }
        val chosen = AudioChoice.choose(candidates.map { it.track }, rule) ?: return fallback()
        val c = candidates.first { it.track === chosen }
        return Pair(ExoTrackSelection.Definition(mappedTrackInfo.getTrackGroups(c.renderer)[c.group], c.index), c.renderer)
    }

    companion object {
        /** [format] as the rule sees it, at [position]. */
        fun trackOf(format: Format, position: Int) = AudioChoice.Track(
            position = position,
            language = format.language,
            title = format.label,
            isDefault = format.selectionFlags and C.SELECTION_FLAG_DEFAULT != 0,
            commentaryFlag = format.roleFlags and C.ROLE_FLAG_COMMENTARY != 0,
            descriptionFlag = format.roleFlags and C.ROLE_FLAG_DESCRIBES_VIDEO != 0,
        )
    }
}

/** Hands [inner] the audio rule of each period it selects for, read from the
 *  period's MediaItem tag ([AudioSlot]): [DefaultTrackSelector] never sees
 *  which period it's choosing for. Everything else is [inner]'s. */
@UnstableApi
class AudioTrackSelector(val inner: RuleTrackSelector) : TrackSelector() {
    private val period = Timeline.Period()
    private val window = Timeline.Window()

    override fun init(listener: InvalidationListener, bandwidthMeter: BandwidthMeter) {
        super.init(listener, bandwidthMeter)
        inner.init(listener, bandwidthMeter)
    }

    override fun release() {
        inner.release()
        super.release()
    }

    override fun selectTracks(
        rendererCapabilities: Array<RendererCapabilities>,
        trackGroups: TrackGroupArray,
        periodId: MediaSource.MediaPeriodId,
        timeline: Timeline,
    ): TrackSelectorResult = synchronized(inner) {
        inner.rule = (itemOf(periodId, timeline)?.localConfiguration?.tag as? AudioSlot)?.rule
        try {
            inner.selectTracks(rendererCapabilities, trackGroups, periodId, timeline)
        } finally {
            inner.rule = null
        }
    }

    private fun itemOf(periodId: MediaSource.MediaPeriodId, timeline: Timeline): MediaItem? {
        if (timeline.isEmpty) return null
        val index = timeline.getIndexOfPeriod(periodId.periodUid)
        if (index == C.INDEX_UNSET) return null
        timeline.getPeriod(index, period)
        return timeline.getWindow(period.windowIndex, window).mediaItem
    }

    override fun onSelectionActivated(info: Any?) = inner.onSelectionActivated(info)
    override fun onParametersActivated(parameters: TrackSelectionParameters?) = inner.onParametersActivated(parameters)
    override fun getParameters(): TrackSelectionParameters = inner.parameters
    override fun setParameters(parameters: TrackSelectionParameters) = inner.setParameters(parameters)
    override fun isSetParametersSupported(): Boolean = inner.isSetParametersSupported
    override fun setAudioAttributes(audioAttributes: AudioAttributes) = inner.setAudioAttributes(audioAttributes)
    override fun getRendererCapabilitiesListener(): RendererCapabilities.Listener? = inner.rendererCapabilitiesListener

    /** The rules changed: tracks are selected again, in place (ExoPlayer
     *  switches the audio without stopping the picture). */
    fun reselect() = invalidate(inner.parameters)
}
