class UserProfile {
  final String uid;
  final String? email;
  final String? name;
  final String? username;

  UserProfile({required this.uid, this.email, this.name, this.username});

  factory UserProfile.fromMap(Map<String, dynamic> map, String uid) {
    return UserProfile(
      uid: uid,
      email: map['email'],
      name: map['name'],
      username: map['username'],
    );
  }

  Map<String, dynamic> toMap() => {
    'email': email,
    'name': name,
    'username': username,
  };
}
