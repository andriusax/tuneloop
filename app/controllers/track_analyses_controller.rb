class TrackAnalysesController < ApplicationController
  before_action :require_login

  # GET /track_analyses
  def index
    @analyses = current_user.track_analyses.order(created_at: :desc)
  end

  # POST /track_analyses
  def create
    analysis = current_user.track_analyses.find_or_initialize_by(
      spotify_track_id: params[:spotify_track_id]
    )
    analysis.assign_attributes(
      track_name:    params[:track_name],
      artist_name:   params[:artist_name],
      album_name:    params[:album_name],
      album_art_url: params[:album_art_url],
      analysed:      false
    )
    analysis.save!

    # Try dataset lookup first — instant, no audio needed
    dataset_track = SpotifyTracksDataset.find_by_track(
      track_name:  params[:track_name],
      artist_name: params[:artist_name]
    )

    if dataset_track
      analysis.update!(
        tempo:            dataset_track.tempo,
        energy:           dataset_track.energy,
        danceability:     dataset_track.danceability,
        valence:          dataset_track.valence,
        acousticness:     dataset_track.acousticness,
        instrumentalness: dataset_track.instrumentalness,
        speechiness:      dataset_track.speechiness,
        liveness:         dataset_track.liveness,
        loudness:         dataset_track.loudness,
        analysed:         true
      )
    else
      # Fall back to ReccoBeats audio upload
      preview_url = params[:preview_url].presence
      preview_url ||= DeezerService.preview_url(
        track_name:  params[:track_name],
        artist_name: params[:artist_name]
      )

      if preview_url.blank?
        return redirect_to tracks_path,
          alert: "No audio preview available for \"#{params[:track_name]}\" — cannot analyse."
      end

      analysis.update_column(:preview_url, preview_url)
      features = ReccobeatsService.analyse(preview_url)

      if features
        analysis.update!(
          tempo:            features["tempo"],
          energy:           features["energy"],
          danceability:     features["danceability"],
          valence:          features["valence"],
          acousticness:     features["acousticness"],
          instrumentalness: features["instrumentalness"],
          speechiness:      features["speechiness"],
          liveness:         features["liveness"],
          loudness:         features["loudness"],
          analysed:         true
        )

        # Save to dataset so future similarity searches include this track.
        # find_or_create_by guards against duplicate analyses of the same track.
        SpotifyTracksDataset.find_or_create_by(spotify_id: params[:spotify_track_id]) do |row|
          row.track_name       = params[:track_name]
          row.artist_name      = params[:artist_name]
          row.album_name       = params[:album_name]
          row.tempo            = features["tempo"]
          row.energy           = features["energy"]
          row.danceability     = features["danceability"]
          row.valence          = features["valence"]
          row.acousticness     = features["acousticness"]
          row.instrumentalness = features["instrumentalness"]
          row.speechiness      = features["speechiness"]
          row.liveness         = features["liveness"]
          row.loudness         = features["loudness"]
        end
      else
        return redirect_to track_analysis_path(analysis),
          alert: "ReccoBeats could not analyse this track. Try again later."
      end
    end

    similar = SpotifyTracksDataset.similar_to(analysis, limit: 10, exclude_name: analysis.track_name)
    if similar.any?
      recs = similar.map do |t|
        { "trackTitle" => t.track_name, "artists" => [ { "name" => t.artist_name } ], "href" => nil }
      end
      analysis.update_column(:recommendations, recs.to_json)
    end

    if params[:source] == "mood"
      session[:mood_analysis_id] = analysis.id
      redirect_to mood_select_path
    else
      redirect_to track_analysis_path(analysis)
    end
  end

  # GET /track_analyses/:id
  def show
    @analysis = current_user.track_analyses.find(params[:id])
    @preview_url = DeezerService.preview_url(track_name: @analysis.track_name, artist_name: @analysis.artist_name)
    @preview_url ||= @analysis.preview_url
  end

  # POST /track_analyses/save_track
  def save_track
    spotify_id = params[:spotify_id]
    success = SpotifyService.new(current_user).save_track(spotify_id)
    render json: { ok: success }, status: (success ? :ok : :unprocessable_entity)
  rescue SpotifyService::ApiError
    render json: { ok: false }, status: :unprocessable_entity
  end

  # GET /track_analyses/similar
  def similar
    features = Data.define(:tempo, :energy, :danceability, :valence, :acousticness, :instrumentalness, :speechiness, :liveness, :loudness).new(
      tempo:            params[:tempo].to_f,
      energy:           params[:energy].to_f,
      danceability:     params[:danceability].to_f,
      valence:          params[:valence].to_f,
      acousticness:     params[:acousticness].to_f,
      instrumentalness: params[:instrumentalness].to_f,
      speechiness:      params[:speechiness].to_f,
      liveness:         params[:liveness].to_f,
      loudness:         params[:loudness].to_f
    )
    @similar_tracks = SpotifyTracksDataset.similar_to(features, limit: 10, exclude_name: params[:exclude_name])

    # Start Deezer preview fetches in background threads
    preview_threads = @similar_tracks.map do |track|
      [ track.spotify_id, Thread.new { DeezerService.preview_url(track_name: track.track_name, artist_name: track.artist_name) } ]
    end

    spotify_ids = @similar_tracks.map(&:spotify_id).compact
    if spotify_ids.any?
      spotify_tracks = SpotifyService.new(current_user).tracks(spotify_ids)
      @artwork = spotify_tracks.each_with_object({}) do |t, h|
        h[t["id"]] = t.dig("album", "images")&.last&.fetch("url", nil)
      end
    else
      @artwork = {}
    end

    @previews = preview_threads.each_with_object({}) do |(id, thread), h|
      h[id] = thread.value
    end

    saved_flags = SpotifyService.new(current_user).tracks_saved?(spotify_ids)
    @saved = spotify_ids.each_with_index.each_with_object({}) { |(id, i), h| h[id] = saved_flags[i] }
  rescue SpotifyService::ApiError
    @artwork = {}
    @previews = {}
    @saved = {}
  end
end
