require "csv"

namespace :spotify do
  desc "Import Spotify tracks dataset from CSV. Usage: rails spotify:import_dataset[path/to/dataset.csv]"
  task :import_dataset, [ :csv_path ] => :environment do |_, args|
    csv_path = args[:csv_path]

    unless csv_path && File.exist?(csv_path)
      puts "ERROR: Please provide a valid CSV path."
      puts "Usage: rails 'spotify:import_dataset[/path/to/dataset.csv]'"
      exit 1
    end

    puts "Importing from #{csv_path}..."
    count    = 0
    skipped  = 0
    batch    = []
    batch_size = 500

    CSV.foreach(csv_path, headers: true) do |row|
      batch << {
        spotify_id:       row["track_id"],
        track_name:       row["track_name"],
        artist_name:      row["artists"]&.gsub(/[\[\]']/, "")&.split(";")&.first&.strip,
        album_name:       row["album_name"],
        tempo:            row["tempo"]&.to_f,
        energy:           row["energy"]&.to_f,
        danceability:     row["danceability"]&.to_f,
        valence:          row["valence"]&.to_f,
        acousticness:     row["acousticness"]&.to_f,
        instrumentalness: row["instrumentalness"]&.to_f,
        speechiness:      row["speechiness"]&.to_f,
        liveness:         row["liveness"]&.to_f,
        loudness:         row["loudness"]&.to_f,
        key:              row["key"]&.to_i,
        mode:             row["mode"]&.to_i,
        duration_ms:      row["duration_ms"]&.to_i,
        popularity:       row["popularity"]&.to_i,
        explicit:         row["explicit"] == "True"
      }

      if batch.size >= batch_size
        SpotifyTracksDataset.insert_all(batch)
        count += batch.size
        batch = []
        print "."
        $stdout.flush
      end
    rescue => e
      skipped += 1
    end

    # Insert remaining
    if batch.any?
      SpotifyTracksDataset.insert_all(batch)
      count += batch.size
    end

    puts "\nDone! Imported #{count} tracks, skipped #{skipped}."
  end
end
