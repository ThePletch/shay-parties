Rails.application.routes.draw do
  get "/health", to: "health#show"
  post "/webhooks/ses", to: "webhooks/ses#create"

  scope "(:locale)", locale: Regexp.union(*I18n.available_locales.map(&:to_s)) do
    devise_for :users,
      controllers: {
        registrations: 'users/registrations',
      },
      defaults: {
        locale: I18n.locale,
      }

    resources :events, except: [:index], shallow: true do
      member do
        get 'ical'
      end

      collection do
        get 'hosted', to: 'events#host_index'
        get 'rsvped', to: 'events#attendee_index'
      end

      resources :comments, only: [:create, :update, :destroy] do
        member do
          put 'undelete'
          post 'reply', to: 'comments#create_reply'
        end
      end

      resources :attendances, only: [:create, :update, :destroy]
      resource :guest_session, only: [:new, :create, :destroy]
      resource :guest_confirmation, only: [:show, :update]
      resources :invites, only: [:new, :create] do
        collection do
          post :preview
        end
      end
      resources :polls, except: [:index, :show], shallow: true do
        resources :poll_responses, only: [:create, :update, :destroy]
      end
    end


    resources :addresses, only: [
      :show,
      # only for testing
      :create,
    ]


    resources :user, shallow: true, only: [] do
      resources :addresses, only: [:create]
    end

    resources :mailing_lists do
      member do
        put :sync_users
        post :add_emails
      end
      resources :emails, only: [:destroy], controller: "mailing_list_emails"
    end

    namespace :admin do
      resources :users, only: [:index, :show] do
        member do
          post :suspend
          post :unsuspend
          post :ban
          post :unban
          post :promote
          post :demote
          post :clear_invite_restriction
        end
      end
    end

    root "home#index"
  end
end
