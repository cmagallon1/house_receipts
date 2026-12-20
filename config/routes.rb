Rails.application.routes.draw do
  # API docs are only exposed in development.
  # Add more robust authentication for prod and the rest of env for other devs
  if Rails.env.development?
    mount Rswag::Ui::Engine => "/api-docs"
    mount Rswag::Api::Engine => "/api-docs"
  end
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Defines the root path route ("/")
  # root "posts#index"

  namespace :v1 do
    resources :estates, shallow: true do
      resources :contracts do
        resources :receipts
      end
    end

    resources :users, only: [ :create ]

    resource :session, only: [ :create, :destroy ]
  end
end
