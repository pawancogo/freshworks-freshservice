# frozen_string_literal: true

module Utils
  class Lfu
    class DLLNode
      attr_accessor :key, :value, :freq, :next, :prev

      def initialize(key, value)
        @key, @value = key, value
        @freq, @next, @prev = 0, nil, nil
      end

      def to_s
        [@key, @value].inspect
      end

      def inspect
        to_s
      end
    end

    class DLL
      attr_accessor :head, :tail

      def initialize
        @head = DLLNode.new(nil, nil)
        @tail = DLLNode.new(nil, nil)
        @head.next = @tail
        @tail.prev = @head
      end

      def unshift(node)
        t = @head.next
        @head.next = node
        node.prev = @head
        node.next = t
        t.prev = node
      end

      def delete(node)
        node.prev.next = node.next
        node.next.prev = node.prev
      end

      def pop
        return if blank?
        t = @tail.prev
        delete(t)
        t
      end

      def blank?
        @head.next == @tail
      end

      def to_s
        t = @head
        str = String.new('HEAD -> ')
        while t.next && t.next.next
          t = t.next
          str.concat("#{t} -> ")
        end
        str.concat('TAIL').inspect
      end

      def inspect
        to_s
      end
    end

    attr_accessor :nodes, :freq, :cap, :min

    def initialize(cap)
      @cap = cap.abs
      @min = 0
      @nodes = {}
      @freq = Hash.new { |h, k| h[k] = DLL.new }
    end

    def get(key)
      return unless @nodes.key?(key)
      update(key)
      @nodes[key].value
    end

    def put(key, value)
      return if @cap == 0

      if @nodes.key?(key)
        update(key)
        @nodes[key].value = value
      else
        if @cap == @nodes.size
          @nodes.delete(@freq[@min].pop.key)
          @freq.delete(@min) if @freq[@min].blank?
        end
        node = DLLNode.new(key, value)
        @min = 0
        @nodes[key] = node
        @freq[@min].unshift(node)
      end

      nil
    end

    def flush
      @min = 0
      @nodes.keys.each { |k| @nodes.delete(k) }
      @freq.keys.each { |k| @freq.delete(k) }
      nil
    end

    def update(key)
      node = @nodes[key]
      @freq[node.freq].delete(node)
      if @freq[node.freq].blank?
        @min += 1 if node.freq == @min
        @freq.delete(node.freq)
      end
      node.freq += 1
      @freq[node.freq].unshift(node)
    end
  end
end
