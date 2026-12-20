import ManagedSettings
import ManagedSettingsUI
import UIKit

/// The Screen Time shield over an app limited by Miqaat Lock, as the owner
/// picked it (2026-12-11): the palette's background (light or dark with the
/// phone), Miqaat Lock's door as the icon, the minutes spent in Huda this
/// window with how to continue, and one honest button, Close (a shield has
/// no way to open Huda). The words come from Huda in the app's language
/// (`MiqaatShieldText`); before it sends them, the bundled strings.
class ShieldConfigurationExtension: ShieldConfigurationDataSource {
    override func configuration(shielding application: Application) -> ShieldConfiguration {
        makeShieldConfig()
    }

    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration {
        makeShieldConfig()
    }

    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        makeShieldConfig()
    }

    override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration {
        makeShieldConfig()
    }

    private func makeShieldConfig() -> ShieldConfiguration {
        let group = UserDefaults(suiteName: "group.com.aw.huda")
        let text = MiqaatShieldText(lookJSON: group?.string(forKey: MiqaatShieldText.lookKey))
        let window = MiqaatShieldText.activeWindow(slotsJSON: group?.string(forKey: MiqaatShieldText.slotsKey), now: Date())
        let progress = MiqaatShieldText.Progress(
            seconds: group?.integer(forKey: "miqaat_accumulated_seconds") ?? 0,
            goalMinutes: group?.integer(forKey: "miqaat_goal_minutes").nonZero
                ?? group?.integer(forKey: "miqaat_goal_duration").nonZero ?? 10,
            slotId: group?.string(forKey: "miqaat_current_slot_id"),
            completed: group?.bool(forKey: "miqaat_goal_completed") ?? false
        )
        let formatter = DateFormatter()
        formatter.locale = text.language.map { Locale(identifier: $0) } ?? .current
        let device24h = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current)?.contains("a") == false
        let fallback: (String) -> String = { [unowned self] in self.localizedString($0) }
        let subtitle = text.subtitle(progress: progress, window: window, device24h: device24h,
                                     am: formatter.amSymbol, pm: formatter.pmSymbol, fallback: fallback)

        let color = { (light: UInt32, dark: UInt32) in
            UIColor { $0.userInterfaceStyle == .dark ? Self.uiColor(dark) : Self.uiColor(light) }
        }
        return ShieldConfiguration(
            backgroundBlurStyle: .systemUltraThinMaterial,
            backgroundColor: color(text.light.background, text.dark.background),
            icon: doorIcon(text, share: Double(progress.seconds) / Double(max(1, progress.goalMinutes) * 60)),
            title: .init(text: text.title(fallback: fallback), color: color(text.light.ink, text.dark.ink)),
            subtitle: .init(text: subtitle, color: color(text.light.sub, text.dark.sub)),
            primaryButtonLabel: .init(text: text.close(fallback: fallback), color: color(text.light.buttonInk, text.dark.buttonInk)),
            primaryButtonBackgroundColor: color(text.light.button, text.dark.button)
        )
    }

    private func localizedString(_ key: String) -> String {
        NSLocalizedString(key, bundle: Bundle(for: type(of: self)), comment: "")
    }

    private static func uiColor(_ argb: UInt32) -> UIColor {
        UIColor(red: CGFloat((argb >> 16) & 0xFF) / 255, green: CGFloat((argb >> 8) & 0xFF) / 255,
                blue: CGFloat(argb & 0xFF) / 255, alpha: CGFloat((argb >> 24) & 0xFF) / 255)
    }

    /// Miqaat Lock's carved door, shut, in a little lamplight; the light
    /// under it grows with the share of the goal done. Light and dark
    /// variants, so the icon follows the phone like the rest of the shield.
    private func doorIcon(_ text: MiqaatShieldText, share: Double) -> UIImage? {
        let asset = UIImageAsset()
        for (style, palette) in [(UIUserInterfaceStyle.light, text.light), (.dark, text.dark)] {
            let traits = UITraitCollection(userInterfaceStyle: style)
            asset.register(drawDoor(palette, share: min(1, max(0, share)), dark: style == .dark), with: traits)
        }
        return asset.image(with: UITraitCollection.current)
    }

    private func drawDoor(_ p: MiqaatShieldText.Palette, share: Double, dark: Bool) -> UIImage {
        let size = CGSize(width: 88, height: 88)
        return UIGraphicsImageRenderer(size: size).image { context in
            let cg = context.cgContext
            let gilt = Self.uiColor(p.gilt), glow = Self.uiColor(p.glow)
            // The lamplight pool behind the door.
            let colors = [glow.withAlphaComponent(dark ? 0.3 : 0.12).cgColor, glow.withAlphaComponent(0).cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                cg.drawRadialGradient(gradient, startCenter: CGPoint(x: 44, y: 50), startRadius: 0,
                                      endCenter: CGPoint(x: 44, y: 50), endRadius: 44, options: [])
            }
            let w: CGFloat = 54, h = w / 0.78, x0 = (size.width - w) / 2, y0: CGFloat = 8
            let lintel = h * 0.17, jamb = w * 0.07
            let leaves = CGRect(x: x0 + jamb, y: y0 + lintel, width: w - jamb * 2, height: h - lintel)
            // A thread of light under and between the leaves, brighter as the goal fills.
            glow.withAlphaComponent(CGFloat(0.25 + 0.6 * share)).setFill()
            UIBezierPath(rect: CGRect(x: leaves.midX - 0.75, y: leaves.minY, width: 1.5, height: leaves.height)).fill()
            Self.uiColor(p.wood).setFill()
            UIBezierPath(rect: leaves.insetBy(dx: 0.5, dy: 0)).fill()
            gilt.setStroke()
            let frame = UIBezierPath(rect: CGRect(x: x0, y: y0, width: w, height: h))
            frame.lineWidth = 1.5; frame.stroke()
            let head = UIBezierPath(rect: CGRect(x: x0, y: y0, width: w, height: lintel))
            head.lineWidth = 1.5; head.stroke()
            // Three lozenges in the lintel.
            for i in 0..<3 {
                let cx = x0 + jamb + (w - jamb * 2) / 3 * (CGFloat(i) + 0.5), cy = y0 + lintel / 2
                let lozenge = Self.lozenge(cx, cy, 3.6, lintel * 0.28)
                lozenge.lineWidth = 1; lozenge.stroke()
            }
            // The two leaves, each with three carved panels.
            let half = leaves.width / 2
            for leaf in 0..<2 {
                let lx = leaves.minX + CGFloat(leaf) * half
                let outline = UIBezierPath(rect: CGRect(x: lx, y: leaves.minY, width: half, height: leaves.height))
                outline.lineWidth = 1.2; outline.stroke()
                gilt.withAlphaComponent(0.55).setStroke()
                for (top, bottom) in [(0.05, 0.21), (0.31, 0.69), (0.79, 0.95)] {
                    let panel = CGRect(x: lx + half * 0.18, y: leaves.minY + leaves.height * top,
                                       width: half * 0.64, height: leaves.height * (bottom - top))
                    let path = UIBezierPath(rect: panel); path.lineWidth = 0.8; path.stroke()
                    let diamond = Self.lozenge(panel.midX, panel.midY, half * 0.14, min(half * 0.21, panel.height * 0.3))
                    diamond.lineWidth = 0.8; diamond.stroke()
                }
                gilt.setStroke()
            }
            // Light spilling over the sill.
            let sill = CGRect(x: leaves.minX, y: y0 + h, width: leaves.width, height: 2)
            glow.withAlphaComponent(CGFloat(0.2 + 0.6 * share)).setFill()
            UIBezierPath(rect: sill).fill()
        }
    }

    private static func lozenge(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> UIBezierPath {
        let path = UIBezierPath()
        path.move(to: CGPoint(x: cx, y: cy - ry)); path.addLine(to: CGPoint(x: cx + rx, y: cy))
        path.addLine(to: CGPoint(x: cx, y: cy + ry)); path.addLine(to: CGPoint(x: cx - rx, y: cy)); path.close()
        return path
    }
}

private extension Int {
    var nonZero: Int? { self == 0 ? nil : self }
}
