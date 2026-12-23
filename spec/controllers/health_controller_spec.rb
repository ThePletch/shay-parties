require "rails_helper"

RSpec.describe HealthController, type: :controller do
  describe "GET #show" do
    it "returns 200 when a database connection can be established" do
      get :show

      expect(response).to have_http_status(:ok)
    end

    it "returns 503 when a database connection cannot be established" do
      allow(ActiveRecord::Base).to receive(:connection).and_raise(ActiveRecord::ConnectionNotEstablished)

      get :show

      expect(response).to have_http_status(:service_unavailable)
    end
  end
end
