// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import "@hotwired/turbo-rails"
import "controllers"

// ── Audio preview player ─────────────────────────────────────
const playIcon  = '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M8 5v14l11-7z"/></svg>'
const pauseIcon = '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M6 19h4V5H6v14zm8-14v14h4V5h-4z"/></svg>'

function stopCurrentAudio() {
  if (window._previewAudio) {
    window._previewAudio.pause()
    window._previewAudio = null
  }
  if (window._previewBtn) {
    window._previewBtn.innerHTML = playIcon
    window._previewBtn.classList.remove("playing")
    window._previewBtn = null
  }
}

let _progressRaf = null

function startProgress(el) {
  stopProgress()
  function tick() {
    const audio = window._previewAudio
    if (audio && !audio.paused && audio.duration) {
      el.style.width = (audio.currentTime / audio.duration * 100) + '%'
    }
    _progressRaf = requestAnimationFrame(tick)
  }
  _progressRaf = requestAnimationFrame(tick)
}

function stopProgress() {
  if (_progressRaf) { cancelAnimationFrame(_progressRaf); _progressRaf = null }
}

window.togglePreview = function(btn, url, progressEl) {
  if (window._previewAudio && window._previewBtn === btn) {
    if (window._previewAudio.paused) {
      window._previewAudio.play()
      btn.innerHTML = pauseIcon
      btn.classList.add("playing")
      if (progressEl) startProgress(progressEl)
    } else {
      window._previewAudio.pause()
      btn.innerHTML = playIcon
      btn.classList.remove("playing")
      stopProgress()
    }
    return
  }
  stopCurrentAudio()
  stopProgress()
  const audio = new Audio(url)
  window._previewAudio = audio
  window._previewBtn = btn
  btn.innerHTML = pauseIcon
  btn.classList.add("playing")
  audio.play()
  if (progressEl) startProgress(progressEl)
  audio.onended = () => {
    btn.innerHTML = playIcon
    btn.classList.remove("playing")
    window._previewAudio = null
    window._previewBtn = null
    stopProgress()
    if (progressEl) progressEl.style.width = '0%'
  }
}

window.fetchAndPlay = function(btn, trackName, artistName) {
  if (btn.dataset.fetching) return
  btn.dataset.fetching = "1"
  btn.classList.add("loading")
  fetch(`/tracks/preview?track_name=${encodeURIComponent(trackName)}&artist_name=${encodeURIComponent(artistName)}`)
    .then(r => r.json())
    .then(data => {
      delete btn.dataset.fetching
      btn.classList.remove("loading")
      if (data.url) {
        btn.setAttribute("onclick", `togglePreview(this, '${data.url.replace(/'/g, "\\'")}')`)
        togglePreview(btn, data.url)
      } else {
        btn.disabled = true
        btn.title = "No preview available"
      }
    })
    .catch(() => {
      delete btn.dataset.fetching
      btn.classList.remove("loading")
    })
}

// ── Save track to Spotify library ────────────────────────────
const savedHeartIcon   = '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M20.84 4.61a5.5 5.5 0 0 0-7.78 0L12 5.67l-1.06-1.06a5.5 5.5 0 0 0-7.78 7.78l1.06 1.06L12 21.23l7.78-7.78 1.06-1.06a5.5 5.5 0 0 0 0-7.78z"/></svg>'
const unsavedHeartIcon = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M20.84 4.61a5.5 5.5 0 0 0-7.78 0L12 5.67l-1.06-1.06a5.5 5.5 0 0 0-7.78 7.78l1.06 1.06L12 21.23l7.78-7.78 1.06-1.06a5.5 5.5 0 0 0 0-7.78z"/></svg>'

window.saveTrack = function(btn, spotifyId) {
  if (btn.classList.contains("saved") || btn.classList.contains("saving")) return
  btn.classList.add("saving")
  fetch("/track_analyses/save_track", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]').content
    },
    body: JSON.stringify({ spotify_id: spotifyId })
  })
  .then(r => r.json())
  .then(data => {
    btn.classList.remove("saving")
    if (data.ok) {
      btn.classList.add("saved")
      btn.innerHTML = savedHeartIcon
      btn.title = "Saved to Spotify"
    }
  })
  .catch(() => btn.classList.remove("saving"))
}

window.onSliderInput = function(input) {
  const display = document.getElementById(input.dataset.display)
  if (!display) return
  const val = parseFloat(input.value)
  const orig = parseFloat(input.dataset.original)
  display.textContent = input.dataset.format === 'pct'
    ? Math.round(val * 100) + '%'
    : input.dataset.format === 'db'
      ? val.toFixed(1) + ' dB'
      : Math.round(val)
  const tolerance = input.dataset.format === 'db' ? 0.1 : 0.005
  const atOriginal = Math.abs(val - orig) < tolerance
  display.classList.toggle('feature-card__value--at-original', atOriginal)
}

window.resetSliders = function() {
  document.querySelectorAll('.feature-slider[data-original]').forEach(slider => {
    slider.value = slider.dataset.original
    slider.dispatchEvent(new Event('input'))
  })
}

function positionSliderMarkers() {
  document.querySelectorAll('.feature-slider[data-original]').forEach(slider => {
    const marker = slider.parentElement.querySelector('.slider-marker')
    if (!marker) return
    const pct = parseFloat(marker.dataset.pct) / 100
    const thumbWidth = 16
    const trackWidth = slider.offsetWidth
    const px = pct * (trackWidth - thumbWidth) + thumbWidth / 2
    marker.style.left = px + 'px'
  })
}

// Initialise slider display colours and marker positions on page load
document.addEventListener("turbo:load", () => {
  document.querySelectorAll('.feature-slider[data-original]').forEach(slider => {
    slider.dispatchEvent(new Event('input'))
  })
  positionSliderMarkers()
})

window.addEventListener("resize", positionSliderMarkers)

// Stop playback on any Turbo navigation
document.addEventListener("turbo:visit", stopCurrentAudio)

// Scroll to similar results after they load
document.addEventListener("turbo:frame-load", (e) => {
  if (e.target.id === "similar-results" && e.target.children.length > 0) {
    e.target.scrollIntoView({ behavior: "smooth", block: "start" })
  }
})
