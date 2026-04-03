class SpotifyTracksDataset < ApplicationRecord
  self.table_name = "spotify_tracks_dataset"

  def self.find_by_track(track_name:, artist_name:)
    where("LOWER(track_name) = ? AND LOWER(artist_name) = ?",
          track_name.downcase, artist_name.downcase).first ||
    where("LOWER(track_name) = ?", track_name.downcase).first
  end

  # Find tracks with similar audio features using Euclidean distance.
  # Features are weighted so tempo (0-200 range) doesn't dominate the 0-1 features.
  def self.similar_to(analysis, limit: 10, exclude_name: nil)
    return [] unless analysis.energy && analysis.danceability && analysis.valence

    tempo_norm       = (analysis.tempo || 120.0) / 200.0
    energy           = analysis.energy.to_f
    danceability     = analysis.danceability.to_f
    valence          = analysis.valence.to_f
    acousticness     = analysis.acousticness.to_f
    instrumentalness = analysis.instrumentalness.to_f

    distance_sql = <<~SQL
      (
        ((tempo / 200.0) - #{tempo_norm}) * ((tempo / 200.0) - #{tempo_norm}) +
        (energy - #{energy}) * (energy - #{energy}) +
        (danceability - #{danceability}) * (danceability - #{danceability}) +
        (valence - #{valence}) * (valence - #{valence}) +
        (acousticness - #{acousticness}) * (acousticness - #{acousticness}) +
        (instrumentalness - #{instrumentalness}) * (instrumentalness - #{instrumentalness})
      )
    SQL

    scope = where.not(energy: nil).where.not(danceability: nil).where.not(valence: nil)
    scope = scope.where("LOWER(track_name) != ?", exclude_name.downcase) if exclude_name.present?
    scope.select("*, (#{distance_sql}) AS distance")
         .order("distance ASC")
         .limit(limit)
  end
end
