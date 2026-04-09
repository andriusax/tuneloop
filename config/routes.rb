Rails.application.routes.draw do
  root "sessions#new"

  get  "/auth/spotify",          to: "sessions#authorize"
  get  "/auth/spotify/callback", to: "sessions#create"
  get  "/auth/failure",          to: "sessions#failure"
  delete "/logout",              to: "sessions#destroy", as: :logout

  get "/dashboard",    to: "dashboard#show",      as: :dashboard
  get "/playlists",    to: "playlists#index",     as: :playlists
  get "/tracks", to: "tracks#index",  as: :tracks

  resources :track_analyses, only: [ :index, :create, :show ] do
    member do
      post :generate_stems
    end
  end

  get "up" => "rails/health#show", as: :rails_health_check
end
