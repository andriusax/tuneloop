class MoodsController < ApplicationController
  before_action :require_login

  VALID_MOODS = %w[sad neutral happy energetic calm romantic].freeze

  # Target valence/energy for each mood (midpoint of the mood range)
  MOOD_TARGETS = {
    "sad"       => { valence: 0.2,  energy: 0.2  },
    "energetic" => { valence: 0.5,  energy: 0.85 },
    "happy"     => { valence: 0.8,  energy: 0.8  },
    "calm"      => { valence: 0.75, energy: 0.2  },
    "romantic"  => { valence: 0.65, energy: 0.35 },
    "neutral"   => { valence: 0.5,  energy: 0.5  },
  }.freeze

  def select
    @analysis = session[:mood_analysis_id] &&
                current_user.track_analyses.find_by(id: session[:mood_analysis_id])
    if @analysis
      @source_preview_url = DeezerService.preview_url(track_name: @analysis.track_name, artist_name: @analysis.artist_name)
      @source_preview_url ||= @analysis.preview_url
    end
  end

  def match
    mood = params[:mood]
    return redirect_to mood_select_path, alert: "Please select a mood." unless VALID_MOODS.include?(mood)

    @mood = mood
    source = session[:mood_analysis_id] &&
             current_user.track_analyses.find_by(id: session[:mood_analysis_id])

    @track = if source&.analysed?
      find_by_similarity(source, mood)
    else
      fallback_random(mood)
    end

    if @track.nil?
      redirect_to mood_select_path, alert: "No tracks found for that mood."
      return
    end

    @preview_url = DeezerService.preview_url(track_name: @track.track_name, artist_name: @track.artist_name)

    if @track.spotify_id.present?
      spotify_tracks = SpotifyService.new(current_user).tracks([ @track.spotify_id ])
      @album_art_url = spotify_tracks.first&.dig("album", "images", 0, "url")
    end
  end

  private

  def find_by_similarity(source, mood)
    target = MOOD_TARGETS[mood]
    anchor = Data.define(:tempo, :energy, :danceability, :valence, :acousticness, :instrumentalness, :speechiness, :liveness, :loudness).new(
      tempo:            source.tempo || 120.0,
      energy:           target[:energy],
      danceability:     source.danceability || 0.5,
      valence:          target[:valence],
      acousticness:     source.acousticness || 0.5,
      instrumentalness: source.instrumentalness || 0.0,
      speechiness:      source.speechiness || 0.05,
      liveness:         source.liveness || 0.1,
      loudness:         source.loudness || -10.0
    )
    results = SpotifyTracksDataset.similar_to(anchor, limit: 5, exclude_name: source.track_name)
    results.sample
  end

  def fallback_random(mood)
    mood_scope(SpotifyTracksDataset.where.not(valence: nil).where.not(energy: nil), mood)
      .order(Arel.sql("RANDOM()"))
      .first
  end

  def mood_scope(relation, mood)
    case mood
    when "sad"       then relation.where("valence < 0.4 AND energy < 0.4")
    when "happy"     then relation.where("valence > 0.6 AND energy > 0.6")
    when "energetic" then relation.where("energy > 0.6")
    when "calm"      then relation.where("valence > 0.6 AND energy < 0.4")
    when "romantic"  then relation.where("valence > 0.5 AND valence < 0.8 AND energy < 0.5")
    when "neutral"   then relation.where("valence >= 0.4 AND valence <= 0.6")
    else relation.none
    end
  end
end
