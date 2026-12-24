# frozen_string_literal: true

require "rails_helper"

RSpec.describe Devise::Mailer, type: :mailer do
  let(:mailer_host) { Rails.application.config.action_mailer.default_url_options[:host] }
  let(:mailer_port) { Rails.application.config.action_mailer.default_url_options[:port] }
  let(:mailer_origin) do
    port_suffix = mailer_port.present? ? ":#{mailer_port}" : ""
    "http://#{mailer_host}#{port_suffix}"
  end

  it "points password reset links at the configured mailer host" do
    user = FactoryBot.create(:user)

    user.send_reset_password_instructions
    mail = ActionMailer::Base.deliveries.last

    expect(mail.body.encoded).to include("#{mailer_origin}/users/password/edit")
    expect(mail.body.encoded).not_to include("aws2.")
  end

  it "identifies password reset mail as coming from Parties for All" do
    user = FactoryBot.create(:user, email: "pat@example.com")

    mail = Devise::Mailer.reset_password_instructions(user, "reset-token")

    expect(mail[:from].display_names).to eq(["Parties for All"])
    expect(mail.subject).to eq("Reset your Parties for All password")
    expect(mail.text_part.decoded).to include("Hello pat@example.com,")
    expect(mail.text_part.decoded).to include("You asked to reset the password for your Parties for All account.")
    expect(mail.text_part.decoded).to include("If you did not request a password reset from Parties for All")
    expect(mail.html_part.decoded).to include("Parties for All")
    expect(mail.html_part.decoded).to include("Change my password")
  end

  it "sends Spanish password reset mail when the locale is Spanish" do
    user = FactoryBot.create(:user, email: "pat@example.com")

    I18n.with_locale(:es) do
      mail = Devise::Mailer.reset_password_instructions(user, "reset-token")

      expect(mail.subject).to eq("Restablece tu contraseña de Parties for All")
      expect(mail.text_part.decoded).to include("Hola pat@example.com,")
      expect(mail.text_part.decoded).to include("Pediste restablecer la contraseña de tu cuenta de Parties for All.")
      expect(mail.html_part.decoded).to include("Cambiar mi contraseña")
    end
  end

  it "points confirmation links at the configured mailer host" do
    user = FactoryBot.create(:user, :unconfirmed)
    user.send_confirmation_instructions
    mail = ActionMailer::Base.deliveries.last

    expect(mail.body.encoded).to include("#{mailer_origin}/users/confirmation")
    expect(mail.body.encoded).not_to include("aws2.")
  end
end
