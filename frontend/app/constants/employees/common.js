const REQUEST_STATUSES = {
  AWAITING_INFO: 1,
  CANCELLED: 2,
  BEING_PROCESSED: 3,
  CLOSESD: 4
}

const STATUS_TYPES = {
  INFO: "info",
  WARNING: "warning",
  ERROR: "error"
}

const getStatusType = (status) => {
  switch (status) {
    case REQUEST_STATUSES.AWAITING_INFO:
      return STATUS_TYPES.WARNING;
    case REQUEST_STATUSES.BEING_PROCESSED:
      return STATUS_TYPES.INFO;
    default:
      return '';
  }
}

export {
  REQUEST_STATUSES,
  getStatusType
}