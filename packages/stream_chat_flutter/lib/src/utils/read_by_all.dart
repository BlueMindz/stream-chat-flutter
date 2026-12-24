import 'package:stream_chat/stream_chat.dart';

/// How far past the joining time a read marker must be to count as a read.
const joinMarkerSlack = Duration(seconds: 2);

/// True when the readers are every other member the group is known to have.
bool readByEveryOtherMember({
  required Iterable<String> memberIds,
  required int? memberCount,
  required String? senderId,
  required Iterable<String> readerIds,
}) {
  final members = memberIds.toSet();
  // Some members are not held on the device: it can't be known, so not read.
  if (memberCount != null && members.length < memberCount) return false;
  final others = members.where((id) => id != senderId).toSet();
  return others.isNotEmpty && readerIds.toSet().containsAll(others);
}

// When each member joined, for those who joined after the message was sent.
Map<String, DateTime> _laterJoiners(Iterable<Member> members, Message message) => {
  for (final member in members)
    if ((member.userId ?? member.user?.id) != null && member.createdAt.isAfter(message.createdAt))
      (member.userId ?? member.user!.id): member.createdAt,
};

/// Who read the message; a later joiner only once they read after joining.
List<Read> realReadsOf(List<Read> reads, Message message, Iterable<Member> members) {
  final joined = _laterJoiners(members, message);
  // Joining sets a read marker by itself, which is not a read.
  return reads.readsOf(message: message).where((read) {
    final joinedAt = joined[read.user.id];
    return joinedAt == null || read.lastRead.isAfter(joinedAt.add(joinMarkerSlack));
  }).toList();
}

/// Who received the message; a later joiner only by a report or a real read.
List<Read> realDeliveriesOf(List<Read> reads, Message message, Iterable<Member> members) {
  final joined = _laterJoiners(members, message);
  return reads.deliveriesOf(message: message).where((read) {
    final joinedAt = joined[read.user.id];
    if (joinedAt == null) return true;
    final reported = read.lastDeliveredAt;
    if (reported != null && !reported.isBefore(message.createdAt)) return true;
    return read.lastRead.isAfter(joinedAt.add(joinMarkerSlack));
  }).toList();
}

/// Whether a sent message shows as read: by all in a group, else by anyone.
bool showsAsRead(Channel? channel, List<Read> reads, Message message) {
  final state = channel?.state;
  if (channel == null || state == null || !channel.isGroup) {
    return reads.readsOf(message: message).isNotEmpty;
  }
  return readByEveryOtherMember(
    memberIds: state.members.map((member) => member.userId ?? member.user?.id).whereType<String>(),
    memberCount: channel.memberCount,
    senderId: message.user?.id,
    readerIds: realReadsOf(reads, message, state.members).map((read) => read.user.id),
  );
}

/// Whether a sent message shows as delivered to at least one other member.
bool showsAsDelivered(Channel? channel, List<Read> reads, Message message) {
  final state = channel?.state;
  if (channel == null || state == null || !channel.isGroup) {
    return reads.deliveriesOf(message: message).isNotEmpty;
  }
  return realDeliveriesOf(reads, message, state.members).isNotEmpty;
}
