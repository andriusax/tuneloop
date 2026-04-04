class CreateSpotifyTracksDataset < ActiveRecord::Migration[8.1]
  def change
    create_table :spotify_tracks_dataset do |t|
      t.string  :spotify_id
      t.string  :track_name
      t.string  :artist_name
      t.string  :album_name
      t.float   :tempo
      t.float   :energy
      t.float   :danceability
      t.float   :valence
      t.float   :acousticness
      t.float   :instrumentalness
      t.float   :speechiness
      t.float   :liveness
      t.float   :loudness
      t.integer :key
      t.integer :mode
      t.integer :duration_ms
      t.integer :popularity
      t.boolean :explicit
    end

    add_index :spotify_tracks_dataset, :spotify_id
    add_index :spotify_tracks_dataset, [ :track_name, :artist_name ]
  end
end
