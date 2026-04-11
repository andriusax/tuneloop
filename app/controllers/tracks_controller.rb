class TracksController < ApplicationController
  before_action :require_login

  def preview
    url = DeezerService.preview_url(track_name: params[:track_name], artist_name: params[:artist_name])
    render json: { url: url }
  end

  def index
    cached = Rails.cache.read(CacheUserTracksJob.cache_key(current_user.id))

    if cached
      @tracks = cached
    else
      # Job hasn't finished yet — show loading state.
      # Only enqueue if no job is already running for this user.
      unless Rails.cache.exist?(CacheUserTracksJob.running_key(current_user.id))
        CacheUserTracksJob.perform_later(current_user.id)
      end
      @loading = true
      @tracks = []
    end
  rescue => e
    @error        = e.message
    @tracks = []
  end
end
