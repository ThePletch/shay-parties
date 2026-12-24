require 'rails_helper'

describe EventsController do

  describe "GET attendee_index" do
    it "redirects to the login page when not logged in" do
      get :attendee_index
      expect(response).to redirect_to new_user_session_path
    end

    context "logged in" do
      before do
        @user = FactoryBot.create(:user)
        sign_in @user
        @later_event = FactoryBot.create(:event, start_time: Time.current, end_time: Time.current + 1.day)
        FactoryBot.create(:attendance, event: @later_event, attendee: @user)
        @later_event_unrsvped = FactoryBot.create(:event, start_time: Time.current, end_time: Time.current + 1.day)
        @earlier_event = FactoryBot.create(:event, start_time: Time.current - 25.hours, end_time: Time.current - 1.day)
        FactoryBot.create(:attendance, event: @earlier_event, attendee: @user)
        @earlier_event_unrsvped = FactoryBot.create(:event, start_time: Time.current - 25.hours, end_time: Time.current - 1.day)
      end

      it "shows future events the user has RSVPed to" do
        get :attendee_index
        expect(assigns(:events)).to match_array([@later_event])
      end

      it "shows past events the user has RSVPed to when past scope specified" do
        get :attendee_index, params: {scope: :past}
        expect(assigns(:events)).to match_array([@earlier_event])
      end
    end
  end

  describe "GET host_index" do
    before do
      @user_a = FactoryBot.create(:user)
      @user_b = FactoryBot.create(:user)
    end

    it "redirects to the login page when not logged in" do
      get :host_index
      expect(response).to redirect_to new_user_session_path
    end

    context "logged in" do
      before do
        sign_in @user_a
      end

      it "shows the current user's future hosted events" do
        FactoryBot.create(:event, start_time: Time.current - 25.hours, end_time: Time.current - 1.day, owner: @user_a)
        later_event = FactoryBot.create(:event, start_time: Time.current, end_time: Time.current + 1.day, owner: @user_a)
        FactoryBot.create(:event, start_time: Time.current, end_time: Time.current + 1.day, owner: @user_b)

        get :host_index
        expect(assigns(:events)).to match_array([later_event])
      end

      it "shows the current user's past hosted events when set to 'past' scope" do
        earlier_a = FactoryBot.create(:event, start_time: Time.current - 25.hours, end_time: Time.current - 1.day, owner: @user_a)
        FactoryBot.create(:event, start_time: Time.current - 25.hours, end_time: Time.current - 1.day, owner: @user_b)
        FactoryBot.create(:event, start_time: Time.current, end_time: Time.current + 1.day, owner: @user_a)

        get :host_index, params: {scope: :past}
        expect(assigns(:events)).to match_array([earlier_a])
      end
    end
  end

  describe "GET show" do
    it "finds an event" do
      event = FactoryBot.create(:event)
      get :show, params: {id: event.to_param}
      expect(assigns(:event)).to eq event
    end

    it "errors if there is no such event" do
      expect { get :show, params: {id: 999999} }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "recognizes a guest from that event's cookie" do
      event = FactoryBot.create(:event)
      attendance = FactoryBot.create(:guest_attendance, event: event, attendee: FactoryBot.create(:guest, name: "Ada Lovelace", email: "ada@example.com"))
      remember_guest(attendance)

      get :show, params: {id: event.to_param}

      expect(assigns(:authenticated_user)).to eq attendance.attendee
      expect(assigns(:attendance)).to eq attendance
    end

    it "does not let another event's guest cookie authenticate this event" do
      event = FactoryBot.create(:event)
      other_attendance = FactoryBot.create(:guest_attendance)
      remember_guest(other_attendance)

      get :show, params: {id: event.to_param}

      expect(assigns(:authenticated_user)).to be_nil
    end

    it "opens the event without authenticating a guest GUID in the URL" do
      event = FactoryBot.create(:event)
      attendance = FactoryBot.create(:guest_attendance, event: event)

      get :show, params: {id: event.to_param, guest_guid: attendance.attendee.guid}

      expect(response).to have_http_status(:ok)
      expect(assigns(:authenticated_user)).to be_nil
    end

    it "stops recognizing a cookie issued before the guest confirmed their email" do
      event = FactoryBot.create(:event)
      guest = FactoryBot.create(:guest)
      attendance = FactoryBot.create(:guest_attendance, event: event, attendee: guest)
      remember_guest(attendance)
      guest.update!(email_confirmed_at: Time.current)

      get :show, params: {id: event.to_param}

      expect(assigns(:authenticated_user)).to be_nil
    end
  end

  describe "GET edit" do
    it "errors if the user doesn't own the event" do
      event = FactoryBot.create(:event)
      user = FactoryBot.create(:user)
      sign_in user

      expect { get :edit, params: {id: event.to_param} }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "finds an event and builds an address for it if it doesn't have one" do
      event = FactoryBot.create(:event, address: nil)
      sign_in event.owner

      get :edit, params: {id: event.to_param}
      expect(assigns(:event)).to eq event
      expect(assigns(:event).address).to be_a_new(Address)
    end
  end

  describe "POST create" do
    it "redirects to the login page if unauthenticated" do
      post :create, params: {event: {}}
      expect(response).to redirect_to(new_user_session_path)
    end

    context "authenticated" do
      before do
        @user = FactoryBot.create(:user)
        sign_in @user
      end

      it "creates the event" do
        start_time = 10.minutes.ago
        post :create, params: {event: {
          title: 'foobar',
          start_time:,
          end_time: Time.current,
        }}
        expect(response).to redirect_to(event_path(assigns(:event)))
        expect(assigns(:event)).to be_persisted
        expect(assigns(:event).title).to eq 'foobar'
        expect(assigns(:event).start_time).to be_within(1.minute).of(start_time)
      end

      it "blocks unconfirmed users from creating events" do
        unconfirmed = FactoryBot.create(:user, :unconfirmed)
        sign_in unconfirmed

        expect {
          post :create, params: {event: {
            title: 'foobar',
            start_time: 10.minutes.ago,
            end_time: Time.current,
          }}
        }.not_to change(Event, :count)

        expect(flash[:alert]).to eq(I18n.t('user.rejection.unconfirmed'))
      end

      # validation spec, specific validation being tested is arbitrary
      it "does not create events that start after they end" do
        end_time = 10.minutes.ago
        start_time = Time.current
        post :create, params: {event: {
          title: 'foobar',
          start_time: start_time.strftime(Event::TIMESTAMP_FORMAT),
          end_time: end_time.strftime(Event::TIMESTAMP_FORMAT),
        }}

        expect(Event.all).to be_empty
        expect(assigns(:event)).not_to be_persisted
        expect(assigns(:event)).not_to be_valid
      end

      it "creates an event with nested address attributes" do
        post :create, params: {event: {
          title: 'foobar',
          start_time: 10.minutes.ago,
          end_time: Time.current,
          address_attributes: {
            street: '123 Main Street',
            city: 'Boston',
            state: 'MA',
            zip_code: '02101',
          },
        }}

        expect(assigns(:event)).to be_persisted
        expect(assigns(:event).address.street).to eq '123 Main Street'
        expect(assigns(:event).address.city).to eq 'Boston'
      end

      it "reuses an address from one of the current user's events" do
        prior_event = FactoryBot.create(:event, owner: @user)

        post :create, params: {event: {
          title: 'foobar',
          start_time: 10.minutes.ago,
          end_time: Time.current,
          address_id: prior_event.address_id,
        }}

        expect(assigns(:event)).to be_persisted
        expect(assigns(:event).address_id).to eq prior_event.address_id
      end

      it "does not attach another user's address" do
        victim_event = FactoryBot.create(:event)

        post :create, params: {event: {
          title: 'foobar',
          start_time: 10.minutes.ago,
          end_time: Time.current,
          address_id: victim_event.address_id,
        }}

        created_event = Event.find_by(title: 'foobar', user_id: @user.id)
        expect(created_event&.address_id).not_to eq victim_event.address_id
        expect(victim_event.reload.address.events.map(&:user_id)).to eq [victim_event.user_id]
      end
    end
  end

  describe "GET new" do
    it "blocks unconfirmed users" do
      user = FactoryBot.create(:user, :unconfirmed)
      sign_in user

      get :new

      expect(response).to redirect_to(root_path)
      expect(flash[:alert]).to eq(I18n.t('user.rejection.unconfirmed'))
    end
  end

  describe "PATCH update" do
    it "errors if the user doesn't own the event" do
      event = FactoryBot.create(:event)
      user = FactoryBot.create(:user)
      sign_in user

      expect { patch :update, params: {id: event.to_param} }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "updates the event" do
      event = FactoryBot.create(:event)
      new_title = event.title + " AAAAA"
      sign_in event.owner
      patch :update, params: {id: event.to_param, event: {
        title: new_title
      }}

      expect(event.reload.title).to eq new_title
    end

    it "creates polls submitted under numeric nested-attribute indexes" do
      event = FactoryBot.create(:event)
      sign_in event.owner

      patch :update, params: {
        id: event.to_param,
        event: {
          polls_attributes: {
            "1700000000001" => {
              question: "Hats?",
              options_attributes: {
                "1700000000002" => {choice: "Yes"},
              },
            },
          },
        },
      }

      event.reload
      expect(event.polls.map(&:question)).to eq ["Hats?"]
      expect(event.polls.includes(:options).flat_map { |poll| poll.options.map(&:choice) }).to eq ["Yes"]
    end

    it "reuses an address from another of the current user's events" do
      user = FactoryBot.create(:user)
      prior_event = FactoryBot.create(:event, owner: user)
      event = FactoryBot.create(:event, owner: user)
      sign_in user

      patch :update, params: {id: event.to_param, event: {
        address_id: prior_event.address_id,
      }}

      expect(event.reload.address_id).to eq prior_event.address_id
    end

    it "keeps the event's current address when that address id is submitted" do
      event = FactoryBot.create(:event)
      original_address_id = event.address_id
      sign_in event.owner

      patch :update, params: {id: event.to_param, event: {
        address_id: original_address_id,
        title: event.title,
      }}

      expect(event.reload.address_id).to eq original_address_id
    end

    it "does not attach another user's address" do
      event = FactoryBot.create(:event)
      original_address_id = event.address_id
      victim_event = FactoryBot.create(:event)
      sign_in event.owner

      patch :update, params: {id: event.to_param, event: {
        address_id: victim_event.address_id,
      }}

      expect(event.reload.address_id).to eq original_address_id
      expect(victim_event.reload.address.events.map(&:user_id)).to eq [victim_event.user_id]
    end
  end

  describe "DELETE destroy" do
    it "errors if the user doesn't own the event" do
      event = FactoryBot.create(:event)
      user = FactoryBot.create(:user)
      sign_in user

      expect { delete :destroy, params: {id: event.to_param} }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "deletes the event and redirects to the host's events list" do
      event = FactoryBot.create(:event)
      sign_in event.owner
      delete :destroy, params: {id: event.to_param}

      expect(Event.find_by(id: event.id)).to be_nil
      expect(response).to redirect_to(hosted_events_path)
    end
  end

end
