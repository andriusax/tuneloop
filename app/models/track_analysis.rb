class TrackAnalysis < ApplicationRecord
  belongs_to :user

  serialize :recommendations, coder: JSON

  def parsed_recommendations
    case recommendations
    when Array  then recommendations
    when String then JSON.parse(recommendations) rescue []
    else []
    end
  end

  KEY_NAMES = %w[C C# D D# E F F# G G# A A# B].freeze

  def key_name
    return nil if key.nil? || key < 0
    KEY_NAMES[key % 12]
  end

  def mode_name
    case mode
    when 0 then "minor"
    when 1 then "major"
    end
  end

  def musical_key
    return nil if key_name.nil?
    [ key_name, mode_name ].compact.join(" ")
  end
end
