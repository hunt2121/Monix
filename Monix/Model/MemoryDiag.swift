import Foundation
import os

/// Діагностика застосунку: збирає дані лише коли ввімкнено «діагностику» в Налаштуваннях (ключ `showDiagnostics`, за замовчуванням вимкнено).
enum Diag {
    static var on: Bool { UserDefaults.standard.bool(forKey: "showDiagnostics") }
}

/// Пам'ять застосунку. iOS не дає виміряти пам'ять окремої вкладки (вебвміст живе в окремих процесах),
/// тому міряємо пам'ять самого застосунку, запас до ліміту й скільки разів система сама вимикала сторінки.
enum MemoryDiag {
    private(set) static var peak: UInt64 = 0
    private(set) static var terminations = 0
    private(set) static var lastEvent = "—"

    /// Скільки застосунок займає зараз (phys_footprint — те, за чим стежить система).
    static func footprint() -> UInt64 {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let kr = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) }
        }
        return kr == KERN_SUCCESS ? info.phys_footprint : 0
    }

    /// Викликається при відкритті, закритті й перемиканні вкладок.
    static func sample(_ why: String) {
        guard Diag.on else { return }
        let f = footprint()
        peak = max(peak, f)
        lastEvent = "\(why): \(mb(f))"
    }
    /// Система вимкнула процес сторінки (нестача пам'яті). Лічильник ведеться завжди: це дешево.
    static func processTerminated() { terminations += 1 }
    static func reset() { peak = 0; terminations = 0; lastEvent = "—" }

    static func mb(_ b: UInt64) -> String { String(format: "%.0f МБ", Double(b) / 1_048_576) }

    /// Рядки для розділу «Пам'ять» у Налаштуваннях.
    static func rows(tabs: Int, thumbBytes: Int) -> [(String, String)] {
        let f = footprint()
        peak = max(peak, f)
        return [("Застосунок зараз", mb(f)),
                ("До ліміту системи", mb(UInt64(os_proc_available_memory()))),
                ("Вкладки (усі живі)", "\(tabs)"),
                ("Знімки вкладок", String(format: "%.1f МБ", Double(thumbBytes) / 1_048_576)),
                ("Перезапуски сторінок системою", "\(terminations)"),
                ("Пік за сеанс", mb(peak))]
    }

    static func report(tabs: Int, thumbBytes: Int) -> String {
        let f = footprint()
        peak = max(peak, f)
        let avail = UInt64(os_proc_available_memory())
        return "Пам'ять: застосунок \(mb(f)), пік \(mb(peak)), до ліміту системи \(mb(avail))\n"
            + "Вкладок \(tabs) (усі живі), знімки \(String(format: "%.1f МБ", Double(thumbBytes) / 1_048_576))\n"
            + "Перезапуски сторінок системою: \(terminations). Остання подія: \(lastEvent)"
    }
}
