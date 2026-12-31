class Team {
  final int id;
  final String name;
  final int? memberCount;

  const Team({required this.id, required this.name, this.memberCount});

  factory Team.fromJson(Map<String, dynamic> json) => Team(
        id: json['id'] as int,
        name: json['name'] as String,
        memberCount: json['member_count'] as int?,
      );
}

class MyTeams {
  final List<Team> teams;
  final int? activeTeamId;

  const MyTeams({required this.teams, this.activeTeamId});

  Team? get activeTeam {
    for (final team in teams) {
      if (team.id == activeTeamId) return team;
    }
    return null;
  }

  factory MyTeams.fromJson(Map<String, dynamic> json) => MyTeams(
        teams: [
          for (final team in json['teams'] as List)
            Team.fromJson(Map<String, dynamic>.from(team as Map)),
        ],
        activeTeamId: json['active_team_id'] as int?,
      );
}
