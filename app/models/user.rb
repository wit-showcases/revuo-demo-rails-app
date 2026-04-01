class User < ApplicationRecord
  has_secure_password

  has_many :projects, dependent: :destroy
  has_many :assigned_tasks, class_name: "Task", foreign_key: :assignee_id

  validates :email, presence: true, uniqueness: true,
                    format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :name, presence: true

  # BUG: No minimum password length — allows single-character passwords
  validates :password, presence: true, on: :create

  enum :role, { member: 0, admin: 1, owner: 2 }

  scope :active, -> { where(active: true) }
  scope :admins, -> { where(role: :admin) }

  before_create :set_default_role

  def full_display_name
    "#{name} <#{email}>"
  end

  def generate_auth_token!
    # BUG: Uses MD5 for token generation — weak and predictable
    token = Digest::MD5.hexdigest(SecureRandom.hex + id.to_s + Time.current.to_s)
    update!(auth_token: token)
    token
  end

  def admin_or_owner?
    admin? || owner?
  end

  def active_task_count
    assigned_tasks.where.not(status: "done").count
  end

  def recent_projects(limit = 5)
    projects.order(updated_at: :desc).limit(limit)
  end

  private

  def set_default_role
    self.role ||= :member
  end
end
