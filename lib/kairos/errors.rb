# frozen_string_literal: true
class Kairos::Errors
  INVALID_GROUP = 'Group does not exist'
  INVALID_BODY = 'invalid body'
  MISSING_GROUP_FIELD = 'group field missing'
  MISSING_JOB_ID_FIELD = 'job_id field missing'
  MISSING_DATA_FIELD = 'data field missing'
  MISSING_SCHEDULED_TIME = 'scheduled_time missing'
  EMPTY_WEBHOOK_OR_SQS_URL = 'either webhook or sqs URL required'
  REQUIRED_TIMEZONE = 'timezone required in recurring job'
  INVALID_TIMEZONE = 'invalid timezone'
  INVALID_PATH = 'path not found'
  CONNECTION_CLOSED = 'connection is not open'
  BULK_API_LIMIT_EXCEEDED = 'Bulk api limit exceeded'
  INVALID_SQS_URL = 'Invalid sqs url'
  MYSQL_CONNECTIVITY_ISSUE = 'Mysql connectivity issue'
  NO_ROWS_FOUND = 'sql: no rows in result set'
  INVALID_WEBHOOK_URL = 'Invalid webhook url'
  UNKNOWN_SERVICE = '401 Unauthorized: Service not found'
  DUPLICATE_SCHEDULE = "Duplicate Schedule found for %{job} with sch-time: %{sch_time}"

  class BadRequestException < StandardError
  end

  class InvalidGroup < BadRequestException
  end

  class InvalidBody < BadRequestException
  end

  class MissingGroupField < BadRequestException
  end

  class MissingJobIdField < BadRequestException
  end

  class MissingDataField < BadRequestException
  end

  class MissingScheduledTime < BadRequestException
  end

  class EmptyWebhookSqs < BadRequestException
  end

  class RequiredTimeZone < BadRequestException
  end

  class InvalidTimeZone < BadRequestException
  end

  class InvalidPath < BadRequestException
  end

  class ConnectionClosed < BadRequestException
  end

  class BulkApiLimitExceeded < BadRequestException
  end

  class InvalidSqsUrl < BadRequestException
  end

  class MysqlError < BadRequestException
  end

  class EmptyRows < BadRequestException
  end

  class InvalidWebhookUrl < BadRequestException
  end

  class UnknownService < BadRequestException
  end

  class UnknownException < BadRequestException
  end
end
