class AddEmailConfirmationToGuests < ActiveRecord::Migration[7.2]
  def change
    add_column :guests, :email_confirmed_at, :datetime
    add_column :guests, :confirmation_sent_at, :datetime
  end
end
