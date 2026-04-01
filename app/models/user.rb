class User < ApplicationRecord
  has_secure_password

  has_many :projects, dependent: :destroy
  has_many :assigned_tasks, class_name: "Task", foreign_key: :assignee_id

  validates :email, presence: true, uniqueness: true,
                    format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :name, presence: true

  enum :role, { member: 0, admin: 1, owner: 2 }

  scope :active, -> { where(active: true) }

  def full_display_name
    "#{name} <#{email}>"
  end
end
