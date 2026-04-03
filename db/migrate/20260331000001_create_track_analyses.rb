class CreateTrackAnalyses < ActiveRecord::Migration[8.0]
  def change
    create_table :track_analyses do |t|
      t.references :user, null: false, foreign_key: true
      t.string :spotify_track_id, null: false
      t.string :track_name
      t.string :artist_name
      t.string :album_name
      t.string :album_art_url
      t.string :preview_url

      # Features computed by Essentia.js
      t.float   :bpm
      t.string  :key_note
      t.string  :key_scale
      t.float   :loudness
      t.float   :dynamic_complexity
      t.float   :energy
      t.float   :zero_crossing_rate
      t.boolean :analysed, default: false

      t.timestamps
    end

    # A user can only have one analysis per track (re-analyzing updates the row)
    add_index :track_analyses, [ :user_id, :spotify_track_id ], unique: true
  end
end
