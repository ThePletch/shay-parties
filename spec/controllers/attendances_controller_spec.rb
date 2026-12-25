require 'rails_helper'

describe AttendancesController do

  describe "POST create" do
    before do
      @event = FactoryBot.create(:event)
    end

    context "when unauthenticated" do
      it "rejects requests with no guest information" do
        post :create, params: {event_id: @event.to_param, attendance: {rsvp_status: "Yes"}, attendee_attributes: {name: nil, email: nil}}
        expect(response).to have_http_status(:unprocessable_content)
        expect(@event.attendances).to be_empty
      end

      it "registers a guest attendance when info is provided" do
        post :create, params: {
          event_id: @event.to_param,
          attendance: {
            rsvp_status: "Yes",
            attendee_attributes: {name: "Steve", email: "steve@steve.steve"},
          },
        }
        expect(@event.attendances.count).to eq 1
        guest = @event.attendances.first.attendee
        expect(guest).to be_a Guest
        expect(guest.name).to eq "Steve"
        expect(guest.email).to eq "steve@steve.steve"
        expect(response).to redirect_to(event_path(@event))
      end

      it "registers a guest attendance with plus-ones" do
        post :create, params: {
          event_id: @event.to_param,
          attendance: {
            rsvp_status: "Yes",
            plus_ones_attributes: {
              "0" => {
                attendee_attributes: {
                  name: "Steve Plus A",
                  email: "stevea@steve.steve",
                },
              },
            },
            attendee_attributes: {name: "Steve", email: "steve@steve.steve"},
          },
        }
        expect(@event.attendances.count).to eq 2
        guest_attendance = @event.attendances.first
        guest = guest_attendance.attendee
        plus_ones = guest_attendance.plus_ones
        expect(plus_ones.length).to eq 1
        expect(plus_ones[0].attendee.name).to eq "Steve Plus A"
        expect(plus_ones[0].parent_attendance.id).to eq guest_attendance.id
        expect(plus_ones[0].event.id).to eq @event.id
        expect(response).to redirect_to(event_path(@event))
      end

      it "emails a confirmation instead of taking over a plus-one with the same email" do
        existing_attendance = FactoryBot.create(:attendance, event: @event)
        plus_one = FactoryBot.create(:guest_attendance, parent_attendance: existing_attendance, event: @event)
        ActionMailer::Base.deliveries.clear

        expect {
          post :create, params: {
            event_id: @event.to_param,
            attendance: {
              rsvp_status: "Yes",
              attendee_attributes: {name: "New Name", email: plus_one.attendee.email},
            },
          }
        }.to change { ActionMailer::Base.deliveries.count }.by(1)

        expect(@event.attendances.count).to eq 2
        expect(plus_one.reload.parent_attendance).to eq existing_attendance
        expect(plus_one.attendee.name).not_to eq "New Name"
        expect(response).to redirect_to(event_path(@event))
      end

      it "emails a confirmation instead of changing an existing guest RSVP" do
        guest = FactoryBot.create(:guest, email: "steve@steve.steve")
        attendance = FactoryBot.create(:guest_attendance, event: @event, attendee: guest, rsvp_status: "Maybe")
        ActionMailer::Base.deliveries.clear

        expect {
          post :create, params: {
            event_id: @event.to_param,
            attendance: {
              rsvp_status: "Yes",
              attendee_attributes: {name: "Steve", email: "Steve@steve.steve"},
            },
          }
        }.to change { ActionMailer::Base.deliveries.count }.by(1)

        expect(attendance.reload.rsvp_status).to eq "Maybe"
        expect(response).to redirect_to(event_path(@event))
      end

      it "asks a guest to sign in when the email belongs to a user RSVP" do
        user = FactoryBot.create(:user, email: "steve@steve.steve")
        FactoryBot.create(:attendance, event: @event, attendee: user)

        post :create, params: {
          event_id: @event.to_param,
          attendance: {
            rsvp_status: "Yes",
            attendee_attributes: {name: "Steve", email: "steve@steve.steve"},
          },
        }

        expect(response).to redirect_to(new_user_session_path)
        expect(@event.attendances.count).to eq 1
      end
    end

    context "with a logged in user" do
      before do
        @user = FactoryBot.create(:user)
        sign_in @user
      end

      it "creates an attendance" do
        post :create, params: {
          event_id: @event.to_param,
          attendance: {rsvp_status: "Yes"}
        }
        expect(@event.attendances.count).to eq 1
        user = @event.attendances.first.attendee
        expect(user).to be_a User
        expect(user).to eq @user
        expect(response).to redirect_to(event_path(@event))
      end

      it "does not change the user's email when attendee attributes are posted" do
        original_email = @user.email
        original_name = @user.name

        post :create, params: {
          event_id: @event.to_param,
          attendance: {
            rsvp_status: "Yes",
            attendee_attributes: {id: @user.id, name: "Hacked Name", email: "hacked@example.com"},
          },
        }

        expect(response).to redirect_to(event_path(@event))
        expect(@event.attendances.count).to eq 1
        expect(@user.reload.email).to eq original_email
        expect(@user.unconfirmed_email).to be_nil
        expect(@user.name).to eq original_name
      end

      it "registers an attendance with plus-ones" do
        post :create, params: {
          event_id: @event.to_param,
          attendance: {
            rsvp_status: "Yes",
            plus_ones_attributes: {
              "0" => {
                attendee_attributes: {name: "Steve Plus A", email: "stevea@steve.steve"},
              },
            },
          },
        }
        expect(@event.attendances.count).to eq 2
        attendance = @event.attendances.first
        plus_ones = attendance.plus_ones
        expect(plus_ones.length).to eq 1
        expect(plus_ones[0].attendee.name).to eq "Steve Plus A"
        expect(plus_ones[0].parent_attendance.id).to eq attendance.id
        expect(response).to redirect_to(event_path(@event))
      end

      it "overwrites a plus-one with the same email" do
        existing_attendance = FactoryBot.create(:attendance, event: @event)
        guest_user = FactoryBot.create(:guest, email: @user.email)
        plus_one = FactoryBot.create(:guest_attendance, parent_attendance: existing_attendance, event: @event, attendee: guest_user)
        post :create, params: {
          event_id: @event.to_param,
          attendance: {rsvp_status: "Yes"},
        }
        expect(@event.attendances.count).to eq 2
        expect(plus_one.reload.parent_attendance).to be_nil
        expect(plus_one.attendee).to eq @user
        expect(plus_one.rsvp_status).to eq "Yes"
        expect(Guest.find_by(id: guest_user.id)).to be_nil
      end

      it "takes over a guest RSVP with the same email" do
        guest = FactoryBot.create(:guest, email: @user.email.upcase)
        guest_attendance = FactoryBot.create(:guest_attendance, event: @event, attendee: guest, rsvp_status: "Maybe")
        post :create, params: {
          event_id: @event.to_param,
          attendance: {rsvp_status: "Yes"},
        }
        expect(@event.attendances.count).to eq 1
        expect(guest_attendance.reload.attendee).to eq @user
        expect(guest_attendance.rsvp_status).to eq "Yes"
        expect(response).to redirect_to(event_path(@event))
      end

      it "does not take over a guest RSVP while the user's email is unconfirmed" do
        unconfirmed_user = FactoryBot.create(:user, :unconfirmed)
        guest_attendance = FactoryBot.create(:guest_attendance, event: @event, attendee: FactoryBot.create(:guest, email: unconfirmed_user.email))
        sign_in unconfirmed_user
        post :create, params: {
          event_id: @event.to_param,
          attendance: {rsvp_status: "Yes"},
        }
        expect(@event.attendances.count).to eq 2
        expect(guest_attendance.reload.attendee).to be_a Guest
      end
    end
  end

  describe "PATCH update" do
    before do
      @event = FactoryBot.create(:event)
    end

    context "unauthenticated" do
      it "redirects to the login page when no guest guid" do
        attendance = FactoryBot.create(:attendance, event: @event)
        patch :update, params: {id: attendance.id, attendance: {rsvp_status: 'No'}}
        expect(response).to redirect_to(new_user_session_path)
      end

      it "does not update another guest's RSVP" do
        attendance = FactoryBot.create(:guest_attendance, event: @event)
        remember_guest(FactoryBot.create(:guest_attendance, event: @event))
        expect {
          patch :update, params: {id: attendance.id, attendance: {rsvp_status: 'No'}}
        }.to raise_error(ActiveRecord::RecordNotFound)
        expect(attendance.reload.rsvp_status).to eq 'Yes'
      end

      context "with a remembered guest" do
        before do
          @attendance = FactoryBot.create(:guest_attendance, event: @event, rsvp_status: 'Yes')
          @guest = @attendance.attendee
          remember_guest(@attendance)
        end

        it "deletes the rsvp and guest if status is 'no rsvp'" do
          patch :update, params: {
            id: @attendance.id,
            attendance: {rsvp_status: 'No RSVP'}
          }
          expect(response).to redirect_to(event_path(@event))
          expect(Attendance.find_by(id: @attendance.id)).to be_nil
          expect(Guest.find_by(id: @guest.id)).to be_nil
        end

        it "updates the rsvp status" do
          patch :update, params: {
            id: @attendance.id,
            attendance: {rsvp_status: 'Maybe'}
          }
          expect(response).to redirect_to(event_path(@event))
          expect(@attendance.reload.rsvp_status).to eq 'Maybe'
        end

        it "rejects changing to an email that already has an RSVP" do
          FactoryBot.create(:guest_attendance, event: @event, attendee: FactoryBot.create(:guest, email: "taken@example.com"))
          patch :update, params: {
            id: @attendance.id,
            attendance: {
              rsvp_status: "Yes",
              attendee_attributes: {id: @guest.id, name: @guest.name, email: "taken@example.com"},
            },
          }
          expect(@guest.reload.email).not_to eq "taken@example.com"
        end

        it "updates the guest email and clears confirmation" do
          @guest.update!(email_confirmed_at: Time.current, confirmation_sent_at: Time.current)
          remember_guest(@attendance)

          patch :update, params: {
            id: @attendance.id,
            attendance: {
              rsvp_status: "Yes",
              attendee_attributes: {id: @guest.id, name: "Maya Chen", email: "maya@example.com"},
            },
          }

          expect(response).to redirect_to(event_path(@event))
          expect(@guest.reload.email).to eq "maya@example.com"
          expect(@guest.name).to eq "Maya Chen"
          expect(@guest.email_confirmed_at).to be_nil
          expect(@guest.confirmation_sent_at).to be_nil
        end

        it "does not alter other RSVPs for guests or users" do
          some_other_attendance = FactoryBot.create(:attendance, event: @event, rsvp_status: 'Yes')
          some_guest_attendance = FactoryBot.create(:guest_attendance, event: @event, rsvp_status: 'Yes')
          patch :update, params: {
            id: @attendance.id,
            attendance: {rsvp_status: 'Maybe'}
          }
          expect(response).to redirect_to(event_path(@event))
          expect(@attendance.reload.rsvp_status).to eq 'Maybe'
          expect(some_other_attendance.reload.rsvp_status).to eq 'Yes'
          expect(some_guest_attendance.reload.rsvp_status).to eq 'Yes'
        end
      end
    end

    context "with a logged in user" do
      before do
        @attendance = FactoryBot.create(:attendance, event: @event)
        @user = @attendance.attendee
        sign_in @user
      end

      it "deletes the rsvp if status is 'no rsvp'" do
        patch :update, params: {
          id: @attendance.id,
          attendance: {rsvp_status: 'No RSVP'}
        }
        expect(response).to redirect_to(event_path(@event))
        expect(Attendance.find_by(id: @attendance.id)).to be_nil
        # make sure it doesn't delete the user, since there's logic to delete guests
        expect(User.find_by(id: @user.id)).to eq @user
      end

      it "updates the rsvp status" do
        patch :update, params: {
          id: @attendance.id,
          attendance: {rsvp_status: 'Maybe'}
        }
        expect(response).to redirect_to(event_path(@event))
        expect(@attendance.reload.rsvp_status).to eq 'Maybe'
      end

      it "does not change the user's email or unconfirmed email" do
        original_email = @user.email
        original_name = @user.name

        patch :update, params: {
          id: @attendance.id,
          attendance: {
            rsvp_status: "Maybe",
            attendee_attributes: {id: @user.id, name: "Hacked Name", email: "hacked@example.com"},
          },
        }

        expect(response).to redirect_to(event_path(@event))
        expect(@attendance.reload.rsvp_status).to eq "Maybe"
        expect(@user.reload.email).to eq original_email
        expect(@user.unconfirmed_email).to be_nil
        expect(@user.name).to eq original_name
      end

      # Mirrors dynamic-list controller form data: mark persisted +1 for destroy, append a new +1 row.
      it "allows removing and adding a plus-one in the same update at the limit" do
        @event.update!(plus_one_max: 1)
        existing = FactoryBot.create(:guest_attendance, parent_attendance: @attendance, event: @event)

        patch :update, params: {
          id: @attendance.id,
          attendance: {
            rsvp_status: "Yes",
            plus_ones_attributes: {
              "0" => {
                id: existing.id,
                event_id: @event.id,
                _destroy: "1",
                attendee_attributes: { id: existing.attendee.id },
              },
              "1784725840912" => {
                event_id: @event.id,
                _destroy: "0",
                attendee_attributes: {
                  name: "New Plus One",
                  email: "new-plus-one@example.com",
                },
              },
            },
          },
        }

        expect(response).to redirect_to(event_path(@event))
        expect(@attendance.reload.plus_ones.count).to eq 1
        expect(@attendance.plus_ones.first.attendee.name).to eq "New Plus One"
        expect(Attendance.find_by(id: existing.id)).to be_nil
      end
    end
  end

  describe "DELETE destroy" do
    before do
      @event = FactoryBot.create(:event)
    end

    context "unauthenticated" do
      it "redirects to the login page when no guest guid" do
        attendance = FactoryBot.create(:attendance, event: @event)
        delete :destroy, params: {id: attendance.id}
        expect(response).to redirect_to(new_user_session_path)
      end

      context "with a remembered guest" do
        before do
          @attendance = FactoryBot.create(:guest_attendance, event: @event, rsvp_status: 'Yes')
          @guest = @attendance.attendee
          remember_guest(@attendance)
        end

        it "redirects to the event page if the guest does not own the rsvp" do
          some_other_attendance = FactoryBot.create(:guest_attendance, event: @event)
          delete :destroy, params: {
            id: some_other_attendance.id,
          }
          expect(response).to redirect_to(event_path(@event))
          expect(Attendance.find_by(id: some_other_attendance.id)).to be_persisted
        end

        it "deletes the rsvp" do
          delete :destroy, params: {
            id: @attendance.id,
          }
          expect(response).to redirect_to(event_path(@event))
          expect(Attendance.find_by(id: @attendance.id)).to be_nil
          expect(Guest.find_by(id: @guest.id)).to be_nil
        end
      end

      context "with a logged in user" do
        before do
          @user = FactoryBot.create(:user)
          sign_in @user
        end

        it "redirects to the event page if the user does not own the rsvp" do
          some_other_attendance = FactoryBot.create(:attendance, event: @event)
          delete :destroy, params: {
            id: some_other_attendance.id
          }
          expect(response).to redirect_to(event_path(@event))
          expect(Attendance.find_by(id: some_other_attendance.id)).to be_persisted
        end

        it "deletes the rsvp if the user owns the rsvp" do
          attendance = FactoryBot.create(:attendance, attendee: @user, event: @event)
          delete :destroy, params: {
            id: attendance.id
          }
          expect(response).to redirect_to(event_path(@event))
          expect(Attendance.find_by(id: attendance.id)).to be_nil
        end

        it "deletes the rsvp if the user owns the event" do
          owned_event = FactoryBot.create(:event, owner: @user)
          attendance = FactoryBot.create(:attendance, event: owned_event)

          delete :destroy, params: {
            id: attendance.id
          }
          expect(response).to redirect_to(event_path(owned_event))
          expect(Attendance.find_by(id: attendance.id)).to be_nil
        end
      end
    end
  end

end
