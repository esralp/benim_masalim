class ChildProfile {
  final String name;
  final int age;
  final String gender;

  ChildProfile({
    required this.name,
    required this.age,
    required this.gender,
  });
}

class GlobalState {
  static final List<ChildProfile> profiles = [];
  static int activeProfileIndex = 0;
  
  static ChildProfile get activeProfile {
    if (profiles.isEmpty) {
      return ChildProfile(name: 'Kahraman', age: 5, gender: 'erkek'); // Fallback
    }
    return profiles[activeProfileIndex];
  }
}
