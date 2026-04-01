# Project Manager API

A Rails 7 API-mode application for managing projects and tasks.

## Requirements

- Ruby 3.2.2
- Rails 7.1
- PostgreSQL 16
- Bundler

## Setup

```bash
bundle install
rails db:create db:schema:load
rails server
```

## API Endpoints

- `GET /health` - Health check
- `GET /projects` - List projects
- `POST /projects` - Create project
- `GET /projects/:id` - Show project
- `PUT /projects/:id` - Update project
- `DELETE /projects/:id` - Delete project
- `GET /projects/:project_id/tasks` - List tasks
- `POST /projects/:project_id/tasks` - Create task

## Running Tests

```bash
bundle exec rspec
```
