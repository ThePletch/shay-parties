# frozen_string_literal: true

require "rails_helper"

RSpec.describe "multipart emails", type: :mailer do
  let(:user) { FactoryBot.create(:user, name: "Pat O'Brien & Co", email: "pat.o'brien@example.com") }
  let(:event) { FactoryBot.create(:event, owner: user, title: "Pat's Food & Drinks") }

  shared_examples "a multipart email" do |expected_text|
    it "has matching plain-text and HTML parts" do
      text = mail.text_part.decoded
      html = mail.html_part.decoded

      expect(mail.mime_type).to eq("multipart/alternative")
      expect(mail.parts.map(&:mime_type)).to eq(["text/plain", "text/html"])
      expect(text).to include(*expected_text)
      expect(text).not_to match(/&(amp|quot|#39);|<[a-z]/i)
      expect(html).to match(/<html>.*<\/html>/m)
      expect(URI.extract(text, %w[http https]) - URI.extract(html, %w[http https])).to be_empty
    end
  end

  describe Devise::Mailer do
    it "sends from the application's address" do
      mail = described_class.password_change(user)

      expect(mail.from).to eq(EventInviteMailer.invite(event: event, host: user, recipient_email: user.email, message: "").from)
      expect(mail[:from].display_names).to eq(["Parties for All"])
    end

    describe "#reset_password_instructions" do
      let(:mail) { described_class.reset_password_instructions(user, "reset-token") }

      it_behaves_like "a multipart email", ["Hello pat.o'brien@example.com,", "Parties for All", "reset_password_token=reset-token"]
    end

    describe "#confirmation_instructions" do
      let(:mail) { described_class.confirmation_instructions(user, "confirmation-token") }

      it_behaves_like "a multipart email", ["Welcome pat.o'brien@example.com!", "confirmation_token=confirmation-token"]
    end

    describe "#password_change" do
      let(:mail) { described_class.password_change(user) }

      it_behaves_like "a multipart email", ["Hello pat.o'brien@example.com!", "your password has been changed"]
    end

    describe "#email_changed" do
      let(:mail) { described_class.email_changed(user) }

      it_behaves_like "a multipart email", ["your email has been changed to pat.o'brien@example.com."]
    end
  end

  describe EventInviteMailer do
    describe "#invite" do
      let(:mail) do
        described_class.invite(event: event, host: user, recipient_email: "ada@example.com", message: "Bring snacks & drinks\nIt's a potluck")
      end

      it_behaves_like "a multipart email", ["Pat's Food & Drinks", "The host, Pat O'Brien & Co", "Bring snacks & drinks", "It's a potluck", "RSVP: http"]
    end
  end

  describe InviteDeliveryMailer do
    describe "#bounce_warning" do
      let(:mail) { described_class.bounce_warning(user, recipient_email: "ada@example.com", remaining: 2) }

      it_behaves_like "a multipart email", ["Hi Pat O'Brien & Co,", "ada@example.com bounced"]
    end

    describe "#restricted" do
      let(:mail) { described_class.restricted(user, reason: :complaint) }

      it_behaves_like "a multipart email", ["Hi Pat O'Brien & Co,", "marked an invite as spam"]
    end
  end

  describe AdminModerationMailer do
    describe "#invite_send_restricted" do
      let(:mail) { described_class.invite_send_restricted(user, user, reason: :bounce_limit) }

      it_behaves_like "a multipart email", ["Pat O'Brien & Co (pat.o'brien@example.com) is restricted", "http"]
    end
  end
end
