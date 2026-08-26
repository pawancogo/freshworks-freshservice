# frozen_string_literal: true
module Solution
  module EntitiesCounts
    def subfolder_counts(folder_ids)
      Account.current.folders
       .where.not(ancestry: nil)
       .where("SUBSTRING_INDEX(ancestry, '/', -1) IN (?)", folder_ids)
       .except(:order)
       .group("SUBSTRING_INDEX(ancestry, '/', -1)")
       .count
    end

    def article_counts(folder_ids)
      Account.current.solution_articles.where(folder_id: folder_ids)
        .where(language: nil, parent_id: nil)
        .group(:folder_id).count
    end
  end
end
