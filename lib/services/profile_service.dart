import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/profile.dart';

class ProfileService {
  final _client = Supabase.instance.client;

  Future<ProfileModel?> getCurrentProfile() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;

    final res = await _client
        .from('profiles')
        .select()
        .eq('id', user.id)
        .maybeSingle();

    if (res == null) {
      // Kayıt yoksa oluştur (RLS insert policy gerekli)
      await _client.from('profiles').insert({'id': user.id});
      return ProfileModel(id: user.id);
    }

    // Gereksiz cast yerine güvenli kopya
    final data = Map<String, dynamic>.from(res);
    return ProfileModel.fromMap(data);
  }

  Future<void> updateProfile(ProfileModel profile) async {
    await _client
        .from('profiles')
        .update(profile.toUpdateMap())
        .eq('id', profile.id);
  }

  Future<void> signOut() async {
    await _client.auth.signOut();
  }
}
