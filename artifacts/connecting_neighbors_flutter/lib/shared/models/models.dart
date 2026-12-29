DateTime _parseDate(dynamic raw) {
  if (raw is DateTime) return raw;
  if (raw is String && raw.isNotEmpty) {
    return DateTime.tryParse(raw) ?? DateTime.now();
  }
  return DateTime.now();
}

DateTime? _parseNullableDate(dynamic raw) {
  if (raw == null) return null;
  if (raw is DateTime) return raw;
  if (raw is String && raw.isNotEmpty) return DateTime.tryParse(raw);
  return null;
}

int _parseInt(dynamic raw, [int fallback = 0]) {
  if (raw is int) return raw;
  if (raw is num) return raw.toInt();
  if (raw is String) return int.tryParse(raw) ?? fallback;
  return fallback;
}

double? _parseNullableDouble(dynamic raw) {
  if (raw == null) return null;
  if (raw is num) return raw.toDouble();
  if (raw is String) return double.tryParse(raw);
  return null;
}

class NeighborhoodUser {
  const NeighborhoodUser({
    required this.id,
    required this.replitId,
    required this.name,
    required this.username,
    this.bio,
    this.apartment,
    this.avatarUrl,
    this.phone,
    this.isVerified = false,
    required this.joinedAt,
    this.colonyId,
    this.isColonyAdmin = false,
    this.isColonyApproved = false,
    this.twitterUrl,
    this.facebookUrl,
    this.linkedinUrl,
    this.instagramUrl,
    this.githubUrl,
  });

  final int id;
  final String replitId;
  final String name;
  final String username;
  final String? bio;
  final String? apartment;
  final String? avatarUrl;
  final String? phone;
  final bool isVerified;
  final DateTime joinedAt;
  final int? colonyId;
  final bool isColonyAdmin;
  final bool isColonyApproved;
  final String? twitterUrl;
  final String? facebookUrl;
  final String? linkedinUrl;
  final String? instagramUrl;
  final String? githubUrl;

  factory NeighborhoodUser.fromJson(Map<String, dynamic> j) => NeighborhoodUser(
        id: _parseInt(j['id']),
        replitId: (j['replitId'] ?? '').toString(),
        name: (j['name'] ?? 'Neighbor').toString(),
        username: (j['username'] ?? '').toString(),
        bio: j['bio'] as String?,
        apartment: j['apartment'] as String?,
        avatarUrl: j['avatarUrl'] as String?,
        phone: j['phone'] as String?,
        isVerified: j['isVerified'] == true,
        joinedAt: _parseDate(j['joinedAt']),
        colonyId: j['colonyId'] == null ? null : _parseInt(j['colonyId']),
        isColonyAdmin: j['isColonyAdmin'] == true,
        isColonyApproved: j['isColonyApproved'] == true,
        twitterUrl: j['twitterUrl'] as String?,
        facebookUrl: j['facebookUrl'] as String?,
        linkedinUrl: j['linkedinUrl'] as String?,
        instagramUrl: j['instagramUrl'] as String?,
        githubUrl: j['githubUrl'] as String?,
      );

  NeighborhoodUser copyWith({
    String? name,
    String? bio,
    String? apartment,
    String? phone,
    String? avatarUrl,
    bool? isVerified,
    int? colonyId,
    bool? isColonyAdmin,
    bool? isColonyApproved,
    String? twitterUrl,
    String? facebookUrl,
    String? linkedinUrl,
    String? instagramUrl,
    String? githubUrl,
  }) =>
      NeighborhoodUser(
        id: id,
        replitId: replitId,
        name: name ?? this.name,
        username: username,
        bio: bio ?? this.bio,
        apartment: apartment ?? this.apartment,
        avatarUrl: avatarUrl ?? this.avatarUrl,
        phone: phone ?? this.phone,
        isVerified: isVerified ?? this.isVerified,
        joinedAt: joinedAt,
        colonyId: colonyId ?? this.colonyId,
        isColonyAdmin: isColonyAdmin ?? this.isColonyAdmin,
        isColonyApproved: isColonyApproved ?? this.isColonyApproved,
        twitterUrl: twitterUrl ?? this.twitterUrl,
        facebookUrl: facebookUrl ?? this.facebookUrl,
        linkedinUrl: linkedinUrl ?? this.linkedinUrl,
        instagramUrl: instagramUrl ?? this.instagramUrl,
        githubUrl: githubUrl ?? this.githubUrl,
      );
}

class Colony {
  const Colony({
    required this.id,
    required this.name,
    required this.description,
    required this.address,
    required this.createdById,
    required this.createdAt,
  });

  final int id;
  final String name;
  final String description;
  final String address;
  final int createdById;
  final DateTime createdAt;

  factory Colony.fromJson(Map<String, dynamic> j) => Colony(
        id: _parseInt(j['id']),
        name: (j['name'] ?? '').toString(),
        description: (j['description'] ?? '').toString(),
        address: (j['address'] ?? '').toString(),
        createdById: _parseInt(j['createdById']),
        createdAt: _parseDate(j['createdAt']),
      );
}

class FeedStats {
  const FeedStats({
    this.totalMembers = 0,
    this.totalPosts = 0,
    this.activeListings = 0,
    this.upcomingEvents = 0,
    this.activeAlerts = 0,
    this.availableResources = 0,
  });

  final int totalMembers;
  final int totalPosts;
  final int activeListings;
  final int upcomingEvents;
  final int activeAlerts;
  final int availableResources;

  factory FeedStats.fromJson(Map<String, dynamic> j) => FeedStats(
        totalMembers: _parseInt(j['totalMembers']),
        totalPosts: _parseInt(j['totalPosts']),
        activeListings: _parseInt(j['activeListings']),
        upcomingEvents: _parseInt(j['upcomingEvents']),
        activeAlerts: _parseInt(j['activeAlerts']),
        availableResources: _parseInt(j['availableResources']),
      );
}

class ActivityItem {
  const ActivityItem({
    required this.id,
    required this.type,
    required this.title,
    required this.description,
    required this.actorName,
    this.actorAvatar,
    required this.createdAt,
  });

  final String id;
  final String type; // post | listing | event | alert | resource
  final String title;
  final String description;
  final String actorName;
  final String? actorAvatar;
  final DateTime createdAt;

  factory ActivityItem.fromJson(Map<String, dynamic> j) => ActivityItem(
        id: (j['id'] ?? '').toString(),
        type: (j['type'] ?? 'post').toString(),
        title: (j['title'] ?? '').toString(),
        description: (j['description'] ?? '').toString(),
        actorName: (j['actorName'] ?? 'Neighbor').toString(),
        actorAvatar: j['actorAvatar'] as String?,
        createdAt: _parseDate(j['createdAt']),
      );

  String get route => switch (type) {
        'listing' => '/marketplace',
        'event' => '/events',
        'alert' => '/alerts',
        'resource' => '/resources',
        _ => '/feed',
      };
}

class CommunityPost {
  const CommunityPost({
    required this.id,
    required this.authorId,
    required this.author,
    this.title,
    required this.content,
    required this.category,
    this.imageUrl,
    this.likesCount = 0,
    this.commentsCount = 0,
    this.isLikedByMe = false,
    required this.createdAt,
  });

  final int id;
  final int authorId;
  final NeighborhoodUser author;
  final String? title;
  final String content;
  final String category;
  final String? imageUrl;
  final int likesCount;
  final int commentsCount;
  final bool isLikedByMe;
  final DateTime createdAt;

  factory CommunityPost.fromJson(Map<String, dynamic> j) => CommunityPost(
        id: _parseInt(j['id']),
        authorId: _parseInt(j['authorId']),
        author: NeighborhoodUser.fromJson(
          (j['author'] as Map?)?.cast<String, dynamic>() ?? const {},
        ),
        title: j['title'] as String?,
        content: (j['content'] ?? '').toString(),
        category: (j['category'] ?? 'general').toString(),
        imageUrl: j['imageUrl'] as String?,
        likesCount: _parseInt(j['likesCount']),
        commentsCount: _parseInt(j['commentsCount']),
        isLikedByMe: j['isLikedByMe'] == true,
        createdAt: _parseDate(j['createdAt']),
      );

  CommunityPost copyWith({
    String? title,
    String? content,
    String? category,
    int? likesCount,
    int? commentsCount,
    bool? isLikedByMe,
  }) =>
      CommunityPost(
        id: id,
        authorId: authorId,
        author: author,
        title: title ?? this.title,
        content: content ?? this.content,
        category: category ?? this.category,
        imageUrl: imageUrl,
        likesCount: likesCount ?? this.likesCount,
        commentsCount: commentsCount ?? this.commentsCount,
        isLikedByMe: isLikedByMe ?? this.isLikedByMe,
        createdAt: createdAt,
      );
}

class PostComment {
  const PostComment({
    required this.id,
    required this.postId,
    required this.authorId,
    required this.author,
    required this.content,
    required this.createdAt,
  });

  final int id;
  final int postId;
  final int authorId;
  final NeighborhoodUser author;
  final String content;
  final DateTime createdAt;

  factory PostComment.fromJson(Map<String, dynamic> j) => PostComment(
        id: _parseInt(j['id']),
        postId: _parseInt(j['postId']),
        authorId: _parseInt(j['authorId']),
        author: NeighborhoodUser.fromJson(
          (j['author'] as Map?)?.cast<String, dynamic>() ?? const {},
        ),
        content: (j['content'] ?? '').toString(),
        createdAt: _parseDate(j['createdAt']),
      );
}

class MarketplaceListing {
  const MarketplaceListing({
    required this.id,
    required this.sellerId,
    required this.seller,
    required this.title,
    required this.description,
    this.price,
    required this.type,
    required this.category,
    this.imageUrl,
    this.isAvailable = true,
    required this.createdAt,
  });

  final int id;
  final int sellerId;
  final NeighborhoodUser seller;
  final String title;
  final String description;
  final double? price;
  final String type; // sell | free | rent
  final String category;
  final String? imageUrl;
  final bool isAvailable;
  final DateTime createdAt;

  factory MarketplaceListing.fromJson(Map<String, dynamic> j) =>
      MarketplaceListing(
        id: _parseInt(j['id']),
        sellerId: _parseInt(j['sellerId']),
        seller: NeighborhoodUser.fromJson(
          (j['seller'] as Map?)?.cast<String, dynamic>() ?? const {},
        ),
        title: (j['title'] ?? '').toString(),
        description: (j['description'] ?? '').toString(),
        price: _parseNullableDouble(j['price']),
        type: (j['type'] ?? 'sell').toString(),
        category: (j['category'] ?? 'other').toString(),
        imageUrl: j['imageUrl'] as String?,
        isAvailable: j['isAvailable'] != false,
        createdAt: _parseDate(j['createdAt']),
      );
}

class CommunityEvent {
  const CommunityEvent({
    required this.id,
    required this.organizerId,
    required this.organizer,
    required this.title,
    required this.description,
    required this.location,
    this.imageUrl,
    required this.startsAt,
    this.endsAt,
    this.rsvpCount = 0,
    this.isRsvpedByMe = false,
    required this.createdAt,
  });

  final int id;
  final int organizerId;
  final NeighborhoodUser organizer;
  final String title;
  final String description;
  final String location;
  final String? imageUrl;
  final DateTime startsAt;
  final DateTime? endsAt;
  final int rsvpCount;
  final bool isRsvpedByMe;
  final DateTime createdAt;

  bool get isPast => (endsAt ?? startsAt).isBefore(DateTime.now());

  factory CommunityEvent.fromJson(Map<String, dynamic> j) => CommunityEvent(
        id: _parseInt(j['id']),
        organizerId: _parseInt(j['organizerId']),
        organizer: NeighborhoodUser.fromJson(
          (j['organizer'] as Map?)?.cast<String, dynamic>() ?? const {},
        ),
        title: (j['title'] ?? '').toString(),
        description: (j['description'] ?? '').toString(),
        location: (j['location'] ?? '').toString(),
        imageUrl: j['imageUrl'] as String?,
        startsAt: _parseDate(j['startsAt']),
        endsAt: _parseNullableDate(j['endsAt']),
        rsvpCount: _parseInt(j['rsvpCount']),
        isRsvpedByMe: j['isRsvpedByMe'] == true,
        createdAt: _parseDate(j['createdAt']),
      );

  CommunityEvent copyWith({int? rsvpCount, bool? isRsvpedByMe}) =>
      CommunityEvent(
        id: id,
        organizerId: organizerId,
        organizer: organizer,
        title: title,
        description: description,
        location: location,
        imageUrl: imageUrl,
        startsAt: startsAt,
        endsAt: endsAt,
        rsvpCount: rsvpCount ?? this.rsvpCount,
        isRsvpedByMe: isRsvpedByMe ?? this.isRsvpedByMe,
        createdAt: createdAt,
      );
}

class SafetyAlert {
  const SafetyAlert({
    required this.id,
    required this.reporterId,
    required this.reporter,
    required this.title,
    required this.description,
    required this.severity,
    this.isResolved = false,
    required this.createdAt,
  });

  final int id;
  final int reporterId;
  final NeighborhoodUser reporter;
  final String title;
  final String description;
  final String severity; // low | medium | high | emergency
  final bool isResolved;
  final DateTime createdAt;

  factory SafetyAlert.fromJson(Map<String, dynamic> j) => SafetyAlert(
        id: _parseInt(j['id']),
        reporterId: _parseInt(j['reporterId']),
        reporter: NeighborhoodUser.fromJson(
          (j['reporter'] as Map?)?.cast<String, dynamic>() ?? const {},
        ),
        title: (j['title'] ?? '').toString(),
        description: (j['description'] ?? '').toString(),
        severity: (j['severity'] ?? 'low').toString(),
        isResolved: j['isResolved'] == true,
        createdAt: _parseDate(j['createdAt']),
      );
}

class SharedResource {
  const SharedResource({
    required this.id,
    required this.offererId,
    required this.offerer,
    required this.title,
    required this.description,
    required this.type, // ride | item | service | childcare
    this.isAvailable = true,
    required this.createdAt,
  });

  final int id;
  final int offererId;
  final NeighborhoodUser offerer;
  final String title;
  final String description;
  final String type;
  final bool isAvailable;
  final DateTime createdAt;

  factory SharedResource.fromJson(Map<String, dynamic> j) => SharedResource(
        id: _parseInt(j['id']),
        offererId: _parseInt(j['offererId']),
        offerer: NeighborhoodUser.fromJson(
          (j['offerer'] as Map?)?.cast<String, dynamic>() ?? const {},
        ),
        title: (j['title'] ?? '').toString(),
        description: (j['description'] ?? '').toString(),
        type: (j['type'] ?? 'item').toString(),
        isAvailable: j['isAvailable'] != false,
        createdAt: _parseDate(j['createdAt']),
      );
}

class HostelListing {
  const HostelListing({
    required this.id,
    required this.name,
    required this.address,
    required this.description,
    required this.contactInfo,
    required this.price,
    required this.colonyId,
    required this.createdById,
    this.isAvailable = true,
    required this.createdAt,
  });

  final int id;
  final String name;
  final String address;
  final String description;
  final String contactInfo;
  final int price;
  final int colonyId;
  final int createdById;
  final bool isAvailable;
  final DateTime createdAt;

  factory HostelListing.fromJson(Map<String, dynamic> j) => HostelListing(
        id: _parseInt(j['id']),
        name: (j['name'] ?? '').toString(),
        address: (j['address'] ?? '').toString(),
        description: (j['description'] ?? '').toString(),
        contactInfo: (j['contactInfo'] ?? '').toString(),
        price: _parseInt(j['price']),
        colonyId: _parseInt(j['colonyId']),
        createdById: _parseInt(j['createdById']),
        isAvailable: j['isAvailable'] != false,
        createdAt: _parseDate(j['createdAt']),
      );
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.receiverId,
    required this.content,
    this.isRead = false,
    this.isEdited = false,
    this.isDeleted = false,
    this.messageType = 'text',
    this.fileUrl,
    this.fileName,
    required this.createdAt,
  });

  final int id;
  final int senderId;
  final int receiverId;
  final String content;
  final bool isRead;
  final bool isEdited;
  final bool isDeleted;
  final String messageType;
  final String? fileUrl;
  final String? fileName;
  final DateTime createdAt;

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
        id: _parseInt(j['id']),
        senderId: _parseInt(j['senderId']),
        receiverId: _parseInt(j['receiverId']),
        content: (j['content'] ?? '').toString(),
        isRead: j['isRead'] == true,
        isEdited: j['isEdited'] == true,
        isDeleted: j['isDeleted'] == true,
        messageType: (j['messageType'] ?? 'text').toString(),
        fileUrl: j['fileUrl'] as String?,
        fileName: j['fileName'] as String?,
        createdAt: _parseDate(j['createdAt']),
      );
}

class Conversation {
  const Conversation({
    required this.neighbor,
    required this.lastMessage,
    this.unreadCount = 0,
  });

  final NeighborhoodUser neighbor;
  final ChatMessage lastMessage;
  final int unreadCount;

  factory Conversation.fromJson(Map<String, dynamic> j) => Conversation(
        neighbor: NeighborhoodUser.fromJson(
          (j['neighbor'] as Map?)?.cast<String, dynamic>() ?? const {},
        ),
        lastMessage: ChatMessage.fromJson(
          (j['lastMessage'] as Map?)?.cast<String, dynamic>() ?? const {},
        ),
        unreadCount: _parseInt(j['unreadCount']),
      );
}

class AppVersionInfo {
  const AppVersionInfo({
    required this.latestVersion,
    required this.apkUrl,
    required this.releaseNotes,
    this.minSupportedVersion,
    this.androidVersionCode,
  });

  final String latestVersion;
  final String apkUrl;
  final String releaseNotes;
  final String? minSupportedVersion;
  final int? androidVersionCode;

  factory AppVersionInfo.fromJson(Map<String, dynamic> j) => AppVersionInfo(
        latestVersion: (j['latestVersion'] ?? '1.0.0').toString(),
        apkUrl: (j['apkUrl'] ?? '').toString(),
        releaseNotes: (j['releaseNotes'] ?? '').toString(),
        minSupportedVersion: j['minSupportedVersion'] as String?,
        androidVersionCode: j['androidVersionCode'] == null
            ? null
            : _parseInt(j['androidVersionCode']),
      );
}

