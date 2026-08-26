# ITILDesk Repository - GitHub Copilot Instructions

## 🏗️ **Repository Overview**
**ITILDesk** is a large-scale Rails application (~50k files) with Ember.js frontend, built by Freshworks for enterprise IT service management.

**Stack**: Ruby 3.4.2, Rails 6.1.7.8, Ember.js 3.28.12, Node.js 22.14, MySQL 8.0, Redis 4.0, Memcached, Karafka/Sidekiq

---

## 🚀 **Build & Development Setup**

### **CRITICAL: Use Containerized Environment**
```bash
# Required setup (one-time)
bash setup/install-fs-jarvis.sh && source ~/.zshrc
fs-jarvis install  # Takes 15-20 minutes
fs-jarvis start

# Development commands
fs-jarvis container-bash --rails      # Rails console/commands
fs-jarvis container-bash --rails-test # RSpec testing
fs-jarvis container-bash --ember       # Ember development
```

### **Manual Setup (If Container Fails)**
```bash
# Ruby (exact version required)
rbenv install 3.4.2 && rbenv local 3.4.2
gem install bundler:2.6.6
bundle config set path vendor/bundle && bundle install  # 10-15 minutes

# Node (exact version required) 
nvm install 22.14 && nvm use 22.14
cd frontend && npm install  # 5-8 minutes, many warnings normal
```

---

## 🧪 **Testing**

```bash
# Backend RSpec (rails-test container)
bundle exec rspec spec/path/to/test_spec.rb
RAILS_ENV=test bundle exec rake db:bootstrap  # If DB issues

# Frontend Ember (ember container)
ember test --server  # Watch mode
ember test --filter='acceptance|integration|unit'
COVERAGE=true ember exam --split=20 --parallel=1  # Coverage
```

---

## 🔧 **Linting & Code Quality**

```bash
# Ruby (rails container)
bundle exec rubocop && bundle exec rubocop --auto-correct
bundle exec brakeman  # Security scan

# JavaScript (ember container) 
npm run lint:js:fix && npm run lint:hbs:fix && npm run lint:scss
```

---

## 📁 **Project Architecture & Directory Structure**

### **Component-Based Backend Architecture**

ITILDesk uses a modular component-based architecture with clear separation of concerns:

#### **Core Components**
- **Services Layer** (`app/services/`) - Business logic encapsulation
  - `admin/` - Administrative operations (accounts, users, workspaces)
  - `tickets/` - Ticket management and processing services
  - `contacts/` - Contact and customer management
  - `portal/` - Portal and knowledge base services
  - `business_hour/` - Business rules and calendar logic
  - `approvals_service/` - Approval workflow handling
  - `workspaces/` - Multi-workspace management
  - `itil/` - ITIL-specific services (change, incident, problem management)

- **Workers Layer** (`app/workers/`) - Background job processing
  - `admin/` - Administrative background tasks
  - `tickets/` - Asynchronous ticket operations
  - `reports/` - Report generation and analytics
  - `integrations/` - External service integration jobs
  - `search/` - Search indexing and updates
  - `export/` - Data export operations
  - `bulk_processing/` - Mass data operations

- **Consumers Layer** (`app/consumers/`) - Kafka message processing
  - `csat/` - Customer satisfaction surveys
  - `skill_core/` - Skills and competency management
  - `time_tracking/` - Time logging and tracking

- **Components Directory** (`/components`) - Modular feature components
  - `itil/` - ITIL service management modules
  - `service_catalog/` - Service catalog functionality
  - `asset/` - Asset management
  - `cmdb/` - Configuration management database
  - `change/` - Change management
  - `problem/` - Problem management
  - `workflow_service/` - Workflow automation
  - `intelligent_assignment/` - AI-powered ticket routing

#### **API Architecture** (`api/`)
- **RESTful API structure** with versioning
- **Nested resource routing** for complex relationships
- **JSON API specification compliance**
- **Rate limiting and throttling** mechanisms

### **Detailed Directory Structure**

#### **Backend Structure**
- `app/controllers/` - Rails controllers (organized by feature domains)
  - `admin/` - Account and system administration
  - `helpdesk/` - Core helpdesk functionality
  - `reports/` - Analytics and reporting
  - `integrations/` - Third-party service integrations
  - `itil/` - ITIL-specific controllers
  - `mobile/` - Mobile API endpoints
- `app/models/` - ActiveRecord models with domain grouping
  - Core entities: `account.rb`, `user.rb`, `agent.rb`, `group.rb`
  - Ticketing: `helpdesk/` subdirectory with ticket-related models
  - ITIL: `itil/` subdirectory for ITSM entities
  - Workspace: `workspace/` subdirectory for multi-tenancy
- `app/services/` - Business logic services (22 main categories)
- `app/workers/` - Sidekiq background jobs (100+ worker types)
- `app/consumers/` - Karafka message consumers
- `app/views/` - ERB templates and JSON builders
- `app/helpers/` - View helpers and utility functions
- `app/mailers/` - Email notification handling
- `lib/` - Custom libraries and extensions
- `spec/` - RSpec tests with support helpers

#### **Frontend Structure**
- `frontend/app/components/` - Ember components
- `frontend/app/models/` - Ember Data models
- `frontend/app/services/` - Ember services
- `frontend/app/templates/` - Handlebars (.hbs) templates
- `frontend/app/helpers/` - Template helpers for Handlebars
- `frontend/tests/` - QUnit tests (acceptance/integration/unit)

### **Key Configuration Files**
- `.rspec`, `.rubocop.yml` - Ruby tooling
- `frontend/.eslintrc.js`, `frontend/package.json` - JS tooling  
- `karafka.rb` - Kafka consumers configuration
- `Gemfile` (Ruby deps), `frontend/package.json` (Node deps)
- `config/routes.rb` + `config/routes/` - Routing configuration

### **Architectural Principles**

#### **Separation of Concerns**
- **Controllers** - Handle HTTP requests, delegate to services
- **Services** - Contain business logic and orchestration
- **Models** - Data persistence and basic validation
- **Workers** - Asynchronous processing and background tasks
- **Consumers** - Message queue processing (Kafka/Karafka)

#### **Multi-Tenancy Strategy**
- **Account-based isolation** - Each customer has separate account
- **Workspace segmentation** - Multiple workspaces per account
- **Data isolation** - Scoped queries prevent cross-tenant access
- **Feature flags** - Workspace-level feature enablement

#### **Service Integration Patterns**
- **API Gateway pattern** - Centralized external service access
- **Event-driven architecture** - Kafka for decoupled communication
- **Background job processing** - Sidekiq for async operations
- **Caching strategy** - Multi-layer caching (Redis + Memcached)

---

## ⚡ **Critical Best Practices**

### **Ruby/Rails**
- **Always use includes/preload** to prevent N+1 queries
- **Use service objects** for business logic, not controllers
- **Background jobs** for long operations (Sidekiq/Karafka)
- **Rails.cache** for expensive operations (Memcached backend)
- **Multiple Redis instances** for specialized purposes (tickets, reports, integrations)
- **Component-based architecture** - modular features in `/components` directory
- **Domain-driven design** - services organized by business domains
- **Multi-tenant architecture** - workspace-based isolation

### **Frontend**
- **Bundle size limits enforced** - check `frontend/config/bundlesize.js`
- **Use Ember services** for shared state
- **Avoid direct DOM manipulation** - use data binding
- **Handlebars templating** - `.hbs` files with component/action patterns
- **Template linting** - configured via `.template-lintrc.js`

### **Testing** 
- **Use `let_it_be`** for expensive setup (test-prof gem)
- **Repository pattern preferred** over `FactoryBot.create`
- **Mock external services** - never make real API calls
- **Include proper RSpec metadata**: `type: :model`, `type: :controller`

---

## 🚨 **Common Build Issues & Solutions**

### **Ruby Issues**
```bash
# Wrong version: "Your Ruby version is 3.2.3, but your Gemfile specified 3.4.2"
rbenv install 3.4.2 && rbenv local 3.4.2

# Permission errors
bundle config set path vendor/bundle

# Missing system deps
sudo apt-get install libpq-dev libxml2-dev libxslt-dev libffi-dev
```

### **Node Issues**
```bash
# Version mismatch - requires exactly 22.14 or 16.20.2
nvm install 22.14 && nvm use 22.14

# SSH key issues (private git deps)
ssh-add ~/.ssh/id_rsa

# Memory issues
export NODE_OPTIONS="--max-old-space-size=4096"
```

### **Test Issues**
```bash
# Database not prepared
RAILS_ENV=test bundle exec rake db:bootstrap

# Stale test data  
RAILS_ENV=test bundle exec rake db:reset
```

---

## 🔍 **CI/CD Pipeline**

### **Triggers**
- **Backend**: Route changes (`config/routes.rb`, `config/routes/**`)
- **Frontend**: Any `frontend/**` changes
- **Bundle size validation**: Enforced with changelog requirement

### **Key Workflows**
- `.github/workflows/backend-ci.yml` - Route validation, OAS spec
- `.github/workflows/frontend-ci.yml` - Tests, bundle size, coverage

---

## 📚 **Critical Dependencies**

### **Runtime Services**
- MySQL 8.4.5, Redis 4.0, Memcached (for Rails.cache)
- Kafka (for consumers), AWS S3 (file storage)

### **Environment Variables**
```bash
RAILS_ENV=development|test|production
NODE_ENV=development|test|production  
FROALA_EDITOR_KEY=<secret>
COVERAGE=true  # For test coverage
```

### **Build Artifacts (Don't Commit)**
- `tmp/cache/`, `log/*.log`, `frontend/node_modules/`
- `frontend/dist/`, `coverage/`, `vendor/bundle/`

---

## ⚠️ **Critical Notes for Copilot**

1. **ALWAYS use containerized environment** (`fs-jarvis`) when possible
2. **Service objects for business logic** - not controllers/models
3. **Mock external services** in tests - never real API calls
4. **Check bundle size impacts** before major frontend changes  
5. **Use repository patterns** for test data over hardcoded values
6. **Include RSpec metadata** (`type: :model`, helpers, `setup :activate_authlogic`)
7. **Run tests in correct environment** (`RAILS_ENV=test`)

**Trust these instructions** - validated against actual codebase and CI. Only explore further if instructions are incomplete or incorrect.

---

## 📋 **Code Review Guidelines**

For GitHub Copilot code review instructions specific to ITILDesk, see: [**Code Review Instructions**](.github/code-review-instructions.md)

These guidelines cover:
- ITILDesk-specific framework patterns (Rails service objects, Ember patterns, RSpec repository patterns)
- Comment format templates with required code snippets
- Critical violations that must be fixed before merge
- Testing patterns specific to ITILDesk (multi-tenant, authentication, Sidekiq modes)