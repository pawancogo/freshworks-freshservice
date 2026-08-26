# frozen_string_literal: true
class Sandbox::ReverseSync::ComputePositions
  class IdPostionMap
    attr_reader :id_to_pos, :pos_to_id, :max_position

    def initialize(id_to_pos)
      @id_to_pos = id_to_pos
      @pos_to_id = id_to_pos.invert
      @max_position = pos_to_id.keys.max
    end

    def position(id)
      id_to_pos[id]
    end

    def id(pos)
      pos_to_id[pos]
    end

    def valid?
      duplicate_pos_tracker = []
      id_to_pos.each do |_id, pos|
        return false if pos.in?(duplicate_pos_tracker)
        duplicate_pos_tracker.push(pos)
      end
      true
    end
  end

  class Result
    attr_reader :invalid_map

    def initialize(computer)
      @computer = computer
      @hsh = {}
      @max_position = computer.sb_map.max_position || 0
      @invalid_map = !computer.valid_computer
    end

    def tracked?(id)
      @hsh.key?(id)
    end

    def position(id)
      @hsh.dig(id, :position)
    end

    def valid?(id)
      @hsh.dig(id, :valid)
    end

    def update(id, position, is_valid)
      @hsh[id] = {position: position, valid: is_valid}
    end

    def maximum
      @max_position += 1
    end
  end

  attr_accessor :pd_map, :sb_map, :sb_modified_ids, :result, :valid_computer

  def initialize(pd_pos_hsh, sb_pos_hsh, sb_modified_ids)
    @pd_map = IdPostionMap.new(pd_pos_hsh)
    @sb_map = IdPostionMap.new(sb_pos_hsh)
    @sb_modified_ids = sb_modified_ids
    @valid_computer = pd_map.valid? && sb_map.valid?
    @result = Result.new(self)
  end

  def perform
    return unless valid_computer
    pd_map.id_to_pos.each do |id, _pos|
      next if @result.tracked?(id)
      validate(id, [])
    end
  end

  def validate(pd_id, path)
    pd_pos = pd_map.position(pd_id)

    return true if path.include?(pd_id) || pd_id.blank?
    return false if sb_modified_ids.include?(pd_id) || pd_pos.blank?

    path.push(pd_id)

    is_next_move_valid = validate(sb_map.id(pd_pos), path)
    result.update(pd_id, pd_pos, is_next_move_valid)
    is_next_move_valid
  end
end
