/// ใส่ค่าจาก Supabase > Project Settings > API Keys
/// key นี้เป็นแบบ publishable ใส่ในแอปได้ (ห้ามใส่ secret หรือ service_role)
/// เว้นว่างไว้ = แอปใช้ได้เฉพาะ Guest Mode
enum Config {
    static let supabaseURL = "https://wkkkknuhdriufnwqovhc.supabase.co"
    static let supabaseKey = "sb_publishable_bFL-OdQhuSBGgfO5myV5Ww_Ia1qpFyM"
}
