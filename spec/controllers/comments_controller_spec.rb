require "rails_helper"

describe CommentsController do
  let(:event) { FactoryBot.create(:event) }

  describe "POST #create" do
    it "allows a confirmed user to comment" do
      user = FactoryBot.create(:user)
      sign_in user

      expect {
        post :create, params: { event_id: event.to_param, comment: { body: "Hello" } }
      }.to change(Comment, :count).by(1)

      expect(response).to redirect_to(event_path(event))
    end

    it "blocks an unconfirmed user from commenting" do
      user = FactoryBot.create(:user, :unconfirmed)
      sign_in user

      expect {
        post :create, params: { event_id: event.to_param, comment: { body: "Hello" } }
      }.not_to change(Comment, :count)

      expect(response).to redirect_to(event_path(event))
      expect(flash[:alert]).to eq(I18n.t("comment.rejection.unconfirmed"))
    end

    it "allows a remembered guest to comment without email confirmation" do
      guest = FactoryBot.create(:guest)
      attendance = FactoryBot.create(:attendance, event: event, attendee: guest)
      remember_guest(attendance)

      expect {
        post :create, params: {
          event_id: event.to_param,
          comment: { body: "Guest hello" },
        }
      }.to change(Comment, :count).by(1)

      expect(response).to redirect_to(event_path(event))
    end
  end

  describe "PATCH #update" do
    it "prevents a host from rewriting another user's comment but still allows delete" do
      host = FactoryBot.create(:user)
      event = FactoryBot.create(:event, owner: host)
      comment = FactoryBot.create(:comment, event: event, body: "Original body")
      sign_in host

      expect {
        patch :update, params: { id: comment.id, comment: { body: "Rewritten by host" } }
      }.to raise_error(ActiveRecord::RecordNotFound)
      expect(comment.reload.body).to eq("Original body")

      delete :destroy, params: { id: comment.id }
      expect(comment.reload.deleted_at).to be_present
      expect(response).to redirect_to(event_path(event))
    end
  end

  describe "DELETE #destroy" do
    it "allows an unconfirmed host to soft-delete a comment on their event" do
      host = FactoryBot.create(:user, :unconfirmed)
      event = FactoryBot.create(:event, owner: host)
      comment = FactoryBot.create(:comment, event: event)
      sign_in host

      delete :destroy, params: { id: comment.id }

      expect(comment.reload.deleted_at).to be_present
      expect(response).to redirect_to(event_path(event))
    end
  end

  describe "PUT #undelete" do
    it "restores a deleted comment" do
      host = FactoryBot.create(:user)
      event = FactoryBot.create(:event, owner: host)
      comment = FactoryBot.create(:comment, event: event, deleted_at: Time.current)
      sign_in host

      put :undelete, params: { id: comment.id }

      expect(comment.reload.deleted_at).to be_nil
      expect(response).to redirect_to(event_path(event))
    end
  end
end
