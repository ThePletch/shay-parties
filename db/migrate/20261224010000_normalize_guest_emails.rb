class NormalizeGuestEmails < ActiveRecord::Migration[7.2]
  def up
    execute "UPDATE guests SET email = LOWER(BTRIM(email))"
  end

  def down
  end
end
