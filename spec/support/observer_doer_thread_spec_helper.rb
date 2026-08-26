# frozen_string_literal: true

# Thread context used by Va::Observer (e.g. Thread.current[:observer_doer_id] in
# Va::Observer::Util#fetch_doer_id). Mailer specs that exercise observer-driven
# paths can wrap examples in +with_observer_doer_id_set_to+.
module ObserverDoerThreadSpecHelper
  def with_observer_doer_id_set_to(user_id)
    previous = Thread.current[:observer_doer_id]
    Thread.current[:observer_doer_id] = user_id
    yield
  ensure
    Thread.current[:observer_doer_id] = previous
  end
end
