# Bulk Import Batch Framework Documentation

## Overview

The Bulk Import Batch Framework provides a scalable, configurable system for bulk importing entities into the application. It uses a batched processing approach to handle large datasets efficiently while maintaining data integrity and providing comprehensive status tracking.


#### **Features:**
- **Centralized Controller**: All bulk operations will go through `BulkImportJobController`
- **Entity-Based Routing**: Routes like `/tickets/bulk` and `/notes/bulk` automatically determine entity type
- **Migration Token Validation**: Required `X-FW-Partner-Migration` header
- **Improved Status API**: Dedicated endpoint for job status with detailed response formatting


## Framework Architecture

### Core Components

```
┌─────────────────────┐    ┌──────────────────────┐    ┌─────────────────────┐
│BulkImportJobControl │────│  Migration Token     │────│ ValidationService   │
│  (/:entity_type)    │    │    Validation        │    │                     │
└─────────────────────┘    └──────────────────────┘    └─────────────────────┘
                                        │
                                        ▼
                           ┌──────────────────────┐
                           │   BulkImportJob      │
                           │                      │
                           └──────────────────────┘
                                        │
                                        ▼
                           ┌──────────────────────┐
                           │ BulkImportProcessor  │
                           │  (Main Orchestrator) │
                           │  - Batch Delay       │
                           └──────────────────────┘
                                        │
                                        ▼
                          ┌──────────────────────┐
                          │BulkImportBatch       │
                          │Processor             │
                          │- Bulk Insert Records │
                          │- Atomic Operations   │
                          └──────────────────────┘
                                        │
                                        ▼
                          ┌──────────────────────┐    ┌──────────────────────┐
                          │BulkImportRecord      │────│EntityProcessorFactory│
                          │Processor             │    │                      │
                          │                      │    └──────────────────────┘
                          │- Error Handling      │                │
                          └──────────────────────┘                ▼
                                        │                ┌──────────────────────┐
                                        ▼                │ Entity Processor     │
                          ┌──────────────────────┐       │ (e.g., Ticket)       │
                          │BulkImportJobRecord   │       │                      │
                          │                      │       │                      │
                          └──────────────────────┘       └──────────────────────┘
```

### Key Features

- **Batched Processing**: Configurable batch sizes (default: 50 records per batch)
- **Asynchronous Processing**: Uses Sidekiq for background job processing
- **Error Handling**: Comprehensive error tracking per record
- **Status Monitoring**: Real-time job and record-level status tracking
- **Framework Agnostic**: Easy to extend for new entity types



## Onboarding New Entities
```
```
### Step 1: Update Supported Entity Types

Add your entity to the `entity_type` enum in `BulkImportJob`:

```ruby
# components/bulk_import/app/models/bulk_import_job.rb
enum entity_type: {
  ticket: 1,
  note: 2,
  problem: 3,                  # Add your new entity

}
```
### Step 2: Create Entity Processor

Create a new entity processor class:

```ruby
# components/bulk_import/lib/bulk_import/processors/your_entity_processor.rb
module BulkImport
  class YourEntityProcessor
    # Required method: create_entity
    # @param record_data [Hash] - The individual record data from JSON payload
    # @param account_id [Integer] - The current account ID
    # @return [ActiveRecord::Base] - The created entity instance
    def create_entity(record_data, account_id)
      # Entity creation logic
      entity = YourEntityModel.create!(
        account_id: account_id,
        name: record_data['name'],
        description: record_data['description'],
        # Map other fields from record_data
        **build_entity_attributes(record_data)
      )
      entity
    end
    zf
    private
    
    def build_entity_attributes(record_data)
      # Custom attribute mapping logic
      {}
    end
  end
end
```

### Step 3: Register Entity Processor

Add your processor to the factory:

```ruby
# components/bulk_import/lib/bulk_import/processors/entity_processor_factory.rb
PROCESSORS = {
  'ticket' => 'BulkImport::TicketEntityProcessor',
  'user' => 'BulkImport::UserEntityProcessor',           # Add your processor
  'asset' => 'BulkImport::AssetEntityProcessor',         # Add your processor
  'change' => 'BulkImport::ChangeEntityProcessor'        # Add your processor
}.freeze
```

### Step 4: Routes Configuration

The Bulk Import Framework now uses centralized routing through the BulkImportJobController. Routes are automatically configured in the framework and support entity-based paths:

- `POST /:entity_type/bulk` - Submit bulk import requests
- `GET /:entity_type/bulk/:job_id/status` - Check job status

Supported entity types: `tickets`, `notes`, `users`, `assets`, `changes`

No additional controller or route configuration is needed for new entities - they will work automatically once added to the enum.

### Step 5: Update Validation Service (Optional)

If you need custom validation limits, update the validation service:

```ruby
# app/services/bulk_import/validation_service.rb
def validate_record_count
  max_records = case @object_type
               when 'tickets' then 50
               when 'users' then 100      # Custom limit for users
               when 'assets' then 25      # Custom limit for assets
               else 50                    # Default limit
               end
  
  if @total_records > max_records
    @errors << {
      code: 'TOO_MANY_RECORDS',
      message: "Number of items should be less than or equal to #{max_records}"
    }
  end
end
```

## API Usage

### Bulk Import Endpoint

```http
POST /{entity_type}/bulk
Content-Type: application/json
X-FW-Partner-Migration: migration_abc123

records:{[
  {
    "name": "Entity 1",
    "description": "Description 1",
    "priority": "high",
    "category": "software"
  },
  {
    "name": "Entity 2",
    "description": "Description 2",
    "priority": "medium",
    "tags": ["urgent", "client-facing"]
  }
]}
```

**Response:**
```json
{
  "job_id": "123e4567-e89b-12d3-a456-426614174000",
  "status": "queued",
  "entity_type": "ticket",
  "total_records": 2,
  "created_at": "2023-10-15T10:30:00Z"
}
```

**Note:** The `X-FW-Partner-Migration` header is now required for security validation.

### Status Check Endpoint

```http
GET /{entity_type}/bulk/{job_id}/status
X-FW-Partner-Migration: migration_abc123
```

**Response:**
```json
{
"job_id": "875fb635-a338-4f8a-b18a-b8afa8779efa",
"status": "success",
"entity_type": "tickets",
"summary": {
    "total_records": 2,
    "processed_records": 2,
    "successful_records": 2,
    "failed_records": 0
},
"created_at": "2025-09-25T10:13:28Z",
"updated_at": "2025-09-25T10:13:33Z",
"started_at": "2025-09-25T10:13:28Z",
"completed_at": "2025-09-25T10:13:33Z",
"success_records": [
    {
        "index": 0,
        "entity_id": 6679
    },
    {
        "index": 1,
        "entity_id": 6684
    }
],
"failed_records": []
}



### Database Queries

Monitor the following tables for job status:
- `bulk_import_jobs`: Overall job status and summary
- `bulk_import_job_records`: Individual record processing status

### Logging

The framework provides comprehensive logging at each processing stage:
- Job creation and queuing
- Batch processing start/completion
- Individual record processing results
- Error details with full context
        

## Model Structure

### BulkImportJob Model

```ruby
# Status enum
enum status: {
  queued: 1,
  processing: 2,
  success: 3,
  failure: 4,
  success_with_failure: 5
}

# Entity type enum
enum entity_type: {
  ticket: 1,
  note: 2
}

### BulkImportJobRecord Model

```ruby
# Status enum
enum status: {
  success: 1,
  failure: 2,
  processing: 3
}

# Entity type enum (for created entities)
enum created_entity_type: {
  ticket: 1,
  note: 2
}

#### Job Processing  
The system processes jobs immediately:
1. **Validation**: Incoming requests are validated for format and content
2. **Job Creation**: Valid requests create database records for tracking
3. **Queue Scheduling**: Jobs are immediately queued to Sidekiq for processing
4. **Background Processing**: Workers process jobs in batches asynchronously


## Troubleshooting

### Common Issues

1. **Jobs getting stuck**: Check Sidekiq queues and worker availability
2. **Memory issues**: Reduce batch size or optimize entity processors
3. **Database timeouts**: Add appropriate database connection pooling
4. **Validation errors**: Review entity processor validation logic
        
#### **Connection Pool Exhaustion**
**Symptoms**: `ActiveRecord::ConnectionTimeoutError: could not obtain a connection from the pool`

**Solutions**:
- Reduce Sidekiq concurrency: Set `:concurrency: 1` in `sidekiq_client.yml`
- Increase database connection pool: Set `pool: 25` in `database.yml`

## Conclusion

The Bulk Import Batch Framework provides a robust, scalable solution for handling bulk data imports. By following this onboarding guide, new entities can be quickly integrated into the framework with minimal code changes while benefiting from comprehensive error handling, status tracking, and performance optimizations.

For additional support or questions about implementation, refer to the existing implementations in the codebase or consult the development team.