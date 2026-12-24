class ApplicationMailer < ActionMailer::Base
  default from: "Parties for All <noreply@#{ENV.fetch('PARTIES_BASE_DOMAIN', 'example.com')}>"
  layout 'mailer'
end
