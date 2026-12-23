require "rails_helper"

describe AddressesController do
  render_views

  describe "GET show" do
    it "requires a signed-in user" do
      address = FactoryBot.create(:event).address

      get :show, params: {id: address.id}, format: :json

      expect(response).to have_http_status(:unauthorized)
    end

    it "returns an address used by one of the current user's events" do
      event = FactoryBot.create(:event)
      sign_in event.owner

      get :show, params: {id: event.address_id}, format: :json

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["street"]).to eq event.address.street
    end

    it "does not return another user's address" do
      victim_event = FactoryBot.create(:event)
      user = FactoryBot.create(:user)
      sign_in user

      expect {
        get :show, params: {id: victim_event.address_id}, format: :json
      }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end
end
