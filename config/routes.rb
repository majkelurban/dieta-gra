Rails.application.routes.draw do
  resource :session
  resource :onboarding, only: %i[show update]
  resources :passwords, param: :token
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  root "plan#show"
  namespace :studio do
    root "dashboard#show"
    resources :users, only: %i[index update]
    resources :products, only: %i[index edit update] do
      post :promote, on: :collection
    end
    resources :piece_suggestions, only: %i[index update destroy]
    resources :challenges, except: :show do
      member do
        post :publish
        post :unpublish
      end
    end
    resources :plans, except: :show do
      member do
        post :publish
        post :unpublish
        post :add_entry
        get :stats
        post :rebuild_stats
        delete :remove_entry
      end
    end
    resources :recipes, except: :show do
      member do
        post :publish
        post :unpublish
        post :add_to_plan
        post :add_ingredient
        delete :remove_ingredient
        put :replace_steps
        put :replace_tags
      end
    end
  end
  resources :challenges, only: :index do
    post :join, on: :member
  end
  resources :creator_plans, only: %i[index show] do
    post :apply, on: :member
    patch :sharing, on: :member
  end
  resources :plan_entries, only: :show do
    post :eat_all, on: :collection
    post :eat, on: :member
    post :uneat, on: :member
    patch :variant, on: :member
    post :rate, on: :member
    patch :ingredient, on: :member
    delete :remove, on: :member
  end
  resources :day_copies, only: :create
  resource :expiring_dismissal, only: :create
  resources :pantry_items, only: %i[index new create update destroy] do
    post :shop, on: :member
    patch :expiry, on: :member
  end
  resources :supplements, only: %i[index new create edit update destroy] do
    post :toggle, on: :member
    post :take_group, on: :collection
    post :restock, on: :member
    post :shop, on: :member
  end
  resources :steps, only: :create
  resource :body_profile, only: :update
  resources :measurements, only: %i[index create] do
    patch :goals, on: :collection
  end
  resources :shopping_lists, only: %i[index show create destroy] do
    post :regenerate, on: :member
    get :finish, on: :member
    post :complete, on: :member
    resources :items, controller: "shopping_list_items", only: %i[create update]
  end
  resources :meal_additions, only: %i[new create]
  resources :product_logs, only: %i[new create destroy]
  resources :cheat_meals, only: :create
  resources :product_piece_suggestions, only: :create
  resources :products, only: %i[new create]
  resource :fit_to_goal, only: %i[new create]
  resources :exercises, only: %i[index new create show] do
    get :catalog, on: :collection
  end
  resources :workouts, only: %i[show create update]
  resources :workout_history, only: :index, path: "workout-history"
  resources :workout_templates, only: %i[index create edit update destroy]
  resources :workout_sets, only: %i[create]
  resources :activity_logs, only: %i[create destroy]
  resources :recipes, only: :index
  resource :profile, only: :show
  resource :account_password, only: :update
  resource :game, only: %i[show update]
end
