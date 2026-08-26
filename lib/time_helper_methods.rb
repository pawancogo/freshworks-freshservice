module TimeHelperMethods
  def timediff_in_words(interval)
    secs  = interval.to_i
    mins  = (secs / 60).to_i
    secs = secs - (mins * 60)

    hours = (mins / 60).to_i
    mins = mins - (hours * 60)

    days  = (hours / 24).to_i
    hours = hours - (days * 24)

    if (interval.to_i <= 0)
      I18n.t('since_a_second')
    elsif days > 0
      I18n.t('no_of_days', :days => "#{days}" , :hours => "#{hours % 24}" )
    elsif hours > 0
      I18n.t('no_of_hours', :hours => "#{hours}", :minutes => "#{mins % 60}" )
    elsif mins > 0
      I18n.t('no_of_minutes', :minutes => "#{mins}", :seconds => "#{secs % 60}" )
    elsif secs >= 0
      I18n.t('no_of_seconds', :seconds => "#{secs}")
    end
  end

  def formatted_time_diff(total_seconds)
    # This method will return output in hours minutes and seconds
    # Sample o/p: 48 hours 2 minutes 3 seconds
    total_seconds = total_seconds > 0 ? total_seconds.round : 0
    hours = total_seconds / (60 * 60)
    minutes = (total_seconds / 60) % 60
    seconds = total_seconds % 60
    resultant_time = ''
    if hours > 0
      resultant_time += (hours > 1) ? "#{I18n.t('date.hours', number: hours)} " : "#{hours} #{I18n.t('date.hour')} "
    end
    if (hours > 0 || minutes > 0)
      resultant_time += (minutes > 1) ? "#{I18n.t('date.minutes', number: minutes)} " : "#{minutes} #{I18n.t('date.minute')} "
    end
    resultant_time += (seconds > 1) ? "#{I18n.t('date.seconds', number: seconds)}" : "#{seconds} #{I18n.t('date.second')}"
    resultant_time
  end
end
