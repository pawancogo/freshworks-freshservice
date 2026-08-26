import { FeedbackFeatureType } from 'freshservice/constants/freddy-feedback/freddy-feedback.enum';

export const DOWNVOTE_REASONS = [
  {
    feedback_type: FeedbackFeatureType.REPLY_GENERATOR,
    reasons: [
      { id: 'poorly_formatted', reasonTitle: 'fs.downvote_reasons.poorly_formatted'},
      { id: 'not_relevant', reasonTitle: 'fs.downvote_reasons.not_relevant'},
      { id: 'not_factually_correct', reasonTitle: 'fs.downvote_reasons.not_factually_correct'},
      { id: 'lacks_empathy', reasonTitle: 'fs.downvote_reasons.lacks_empathy'},
      { id: 'reason_not_listed', reasonTitle: 'fs.downvote_reasons.others'}
    ]
  },
  {
    feedback_type: FeedbackFeatureType.SUMMARY_GENERATOR,
    reasons: [
      { id: 'too_long', reasonTitle: 'fs.downvote_reasons.too_long'},
      { id: 'too_short', reasonTitle: 'fs.downvote_reasons.too_short'},
      { id: 'not_factually_correct', reasonTitle: 'fs.downvote_reasons.not_factually_correct'},
      { id: 'poorly_formatted', reasonTitle: 'fs.downvote_reasons.poorly_formatted' },
      { id: 'reason_not_listed', reasonTitle: 'fs.downvote_reasons.others'}
    ]
  },
  {
    feedback_type: FeedbackFeatureType.RESOLUTION_GENERATOR,
    reasons: [
      { id: 'too_long', reasonTitle: 'fs.downvote_reasons.too_long'},
      { id: 'too_short', reasonTitle: 'fs.downvote_reasons.too_short'},
      { id: 'not_factually_correct', reasonTitle: 'fs.downvote_reasons.not_factually_correct'},
      { id: 'poorly_formatted', reasonTitle: 'fs.downvote_reasons.poorly_formatted' },
      { id: 'reason_not_listed', reasonTitle: 'fs.downvote_reasons.others'}
    ]
  },
  {
    feedback_type: FeedbackFeatureType.WRITING_ASSISTANT,
    reasons: [
      { id: 'poorly_formatted', reasonTitle: 'fs.downvote_reasons.poorly_formatted' },
      { id: 'not_relevant', reasonTitle: 'fs.downvote_reasons.not_relevant' },
      { id: 'lacks_empathy', reasonTitle: 'fs.downvote_reasons.lacks_empathy'},
      { id: 'reason_not_listed', reasonTitle: 'fs.downvote_reasons.others'}
    ]
  },
  {
    feedback_type: FeedbackFeatureType.SKILL_FEEDBACK,
    reasons: [
      { id: 'partly_accurate', reasonTitle: 'fs.downvote_reasons.partly_accurate'},
      { id: 'totally_inaccurate', reasonTitle: 'fs.downvote_reasons.totally_inaccurate'},
      { id: 'reason_not_listed', reasonTitle: 'fs.downvote_reasons.reason_not_listed'}
    ]
  },
  {
    feedback_type: FeedbackFeatureType.AUTO_TRANSLATE,
    reasons: [
      { id: 'detected_language_incorrect', reasonTitle: 'fs.downvote_reasons.auto_translate.detected_language_incorrect' },
      { id: 'mistranslated_words', reasonTitle: 'fs.downvote_reasons.auto_translate.mistranslated_words' },
      { id: 'change_in_tone', reasonTitle: 'fs.downvote_reasons.auto_translate.change_in_tone' },
      { id: 'awkward_phrasing', reasonTitle: 'fs.downvote_reasons.auto_translate.awkward_phrasing' },
      { id: 'reason_not_listed', reasonTitle: 'fs.downvote_reasons.auto_translate.reason_not_listed' }
    ]
  }
];
export const MIN_CHAR_COUNT = 1;
export const OTHER_REASON = 'others';
