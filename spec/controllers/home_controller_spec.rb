require "rails_helper"

describe HomeController do
  describe "GET #index" do
    it "attaches the signed-in user id to the Sentry scope" do
      user = FactoryBot.create(:user)
      sign_in user

      get :index

      expect(Sentry.get_current_scope.user).to eq(id: user.id)
    end

    it "clears the Sentry user when nobody is signed in" do
      Sentry.set_user(id: 123)

      get :index

      expect(Sentry.get_current_scope.user).to eq({})
    end
  end
end
