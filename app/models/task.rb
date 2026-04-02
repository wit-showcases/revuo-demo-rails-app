class Task < ApplicationRecord
  belongs_to :project
  belongs_to :assignee, class_name: "User", optional: true

  # BUG: No validations — title, status, priority all unvalidated

  # BUG: default_scope causes issues with joins and unscoped queries
  default_scope { order(created_at: :desc) }

  scope :by_priority, -> { order(Arel.sql("CASE priority WHEN 'critical' THEN 0 WHEN 'high' THEN 1 WHEN 'medium' THEN 2 WHEN 'low' THEN 3 END")) }
  scope :overdue, -> { where("due_date < ?", Date.current).where.not(status: "done") }
  scope :unassigned, -> { where(assignee_id: nil) }
  scope :high_priority, -> { where(priority: %w[high critical]) }

  before_save :normalize_title

  def overdue?
    due_date.present? && due_date < Date.current && status != "done"
  end

  def days_until_due
    return nil unless due_date.present?

    (due_date - Date.current).to_i
  end

  def status_label
    {
      "todo" => "To Do",
      "in_progress" => "In Progress",
      "review" => "In Review",
      "done" => "Done"
    }[status] || status
  end

  def priority_weight
    { "critical" => 4, "high" => 3, "medium" => 2, "low" => 1 }[priority] || 0
  end

  private

  def normalize_title
    self.title = title&.strip
  end
end
