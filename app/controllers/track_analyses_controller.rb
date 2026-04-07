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

    redirect_to track_analysis_path(analysis)
  end

  # GET /track_analyses/:id
  def show
    @analysis = current_user.track_analyses.find(params[:id])
  end

  # POST /track_analyses/:id/generate_mureka
  # Enqueues a background job to generate an AI instrumental via Mureka.
  # Sets mureka_status to "pending" immediately so the UI can show a loading state.
  def generate_mureka
    @analysis = current_user.track_analyses.find(params[:id])
    @analysis.update_column(:mureka_status, "pending")
    GenerateMurekaTrackJob.perform_later(@analysis.id)
    # Redirect back to the analysis page immediately with a notice — the job runs in the background.
    redirect_to track_analysis_path(@analysis), notice: "Generating AI instrumental — check back in ~1 minute."
  end
end
