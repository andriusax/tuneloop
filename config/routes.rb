Rails.application.routes.draw do
  root "sessions#new"

  get  "/auth/spotify",          to: "sessions#authorize"
  get  "/auth/spotify/callback", to: "sessions#create"
  get  "/auth/failure",          to: "sessions#failure"
  delete "/logout",              to: "sessions#destroy", as: :logout

  get "/dashboard",    to: "dashboard#show",      as: :dashboard
  get "/playlists",    to: "playlists#index",     as: :playlists
  get "/tracks", to: "tracks#index",  as: :tracks

  # Standard routes for track analyses — only the three we use: list all, create new, view one.
  # The member block adds an extra route that applies to a specific record (includes :id in the URL).
  # post :generate_mureka creates POST /track_analyses/:id/generate_mureka → generate_mureka action.
  resources :track_analyses, only: [ :index, :create, :show ] do
    member do
      post :generate_mureka
    end
  end

  get "up" => "rails/health#show", as: :rails_health_check
end
