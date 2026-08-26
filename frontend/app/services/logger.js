import Service from '@ember/service';

export default class LoggerService extends Service {
  shouldLog() {
    return (window.APP_ENV === 'development' ||  window.APP_ENV === 'staging');
  }

  log(message, ...args) {
    if (this.shouldLog()) {
      console.log(`[LOG]: ${message}`, ...args);
    }
  }

  info(message, ...args) {
    if (this.shouldLog()) {
      console.info(`[INFO]: ${message}`, ...args);
    }
  }

  warn(message, ...args) {
    if (this.shouldLog()) {
      console.warn(`[WARN]: ${message}`, ...args);
    }
  }

  error(message, ...args) {
    if (this.shouldLog()) {
      console.error(`[ERROR]: ${message}`, ...args);
    }
  }

  debug(message, ...args) {
    if (this.shouldLog()) {
      console.debug(`[DEBUG]: ${message}`, ...args);
    }
  }
}
