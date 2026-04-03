class ReplaceEssentiaWithReccobeats < ActiveRecord::Migration[8.0]
  def change
    # Remove Essentia.js-specific columns
    remove_column :track_analyses, :bpm
    remove_column :track_analyses, :key_note
    remove_column :track_analyses, :key_scale
    remove_column :track_analyses, :dynamic_complexity
    remove_column :track_analyses, :zero_crossing_rate
    # energy and loudness already exist — ReccoBeats uses the same names

    # Add ReccoBeats columns
    add_column :track_analyses, :tempo,            :float
    add_column :track_analyses, :danceability,     :float
    add_column :track_analyses, :valence,          :float
    add_column :track_analyses, :acousticness,     :float
    add_column :track_analyses, :instrumentalness, :float
    add_column :track_analyses, :speechiness,      :float
    add_column :track_analyses, :liveness,         :float
    add_column :track_analyses, :key,              :integer
    add_column :track_analyses, :mode,             :integer
  end
end
