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

  it "points confirmation links at the configured mailer host" do
    user = FactoryBot.create(:user, :unconfirmed)
    user.send_confirmation_instructions
    mail = ActionMailer::Base.deliveries.last

    expect(mail.body.encoded).to include("#{mailer_origin}/users/confirmation")
    expect(mail.body.encoded).not_to include("aws2.")
  end
end
