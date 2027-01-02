Rails.application.routes.draw do
  namespace :api do
    namespace :v1 do
      post "signup", to: "auth#signup"
      post "login", to: "auth#login"
      delete "logout", to: "auth#logout"
      get "me", to: "auth#me"
      resources :videos, only: [:create, :show, :index, :update] do
        resource :like, only: [:create, :destroy]
      end
      resources :comments, only: [:create, :index, :update] do
        resource :like, only: [:create, :destroy]
      end
      resources :profiles, only: [:create, :update]
    end
  end
end