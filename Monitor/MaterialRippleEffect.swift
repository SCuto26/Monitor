//
//  MaterialRippleEffect.swift
//  Monitor
//
//  Created on 5/5/25.
//

import SwiftUI
import UIKit

// MARK: - Material Design Ripple Effect
struct MaterialRippleEffect: UIViewRepresentable {
    var startPoint: CGPoint
    var color: UIColor
    var duration: TimeInterval
    var radius: CGFloat
    var fadeAfter: TimeInterval
    
    func makeUIView(context: Context) -> UIView {
        let view = UIView(frame: .zero)
        view.backgroundColor = .clear
        return view
    }
    
    func updateUIView(_ uiView: UIView, context: Context) {
        // Clear previous animations
        uiView.layer.sublayers?.forEach { $0.removeFromSuperlayer() }
        
        // Create a new ripple animation when view is updated
        addRippleAnimation(to: uiView)
    }
    
    private func addRippleAnimation(to view: UIView) {
        // Create a shape layer for the ripple
        let rippleLayer = CAShapeLayer()
        rippleLayer.fillColor = color.withAlphaComponent(0.3).cgColor
        
        // Initial position is where the status pill is (right side of card)
        // We'll start with a tiny circle and expand it
        let startRadius: CGFloat = 5.0
        
        // Create start and end path for animation
        let startPath = UIBezierPath(arcCenter: startPoint,
                                     radius: startRadius,
                                     startAngle: 0,
                                     endAngle: CGFloat(2 * Double.pi),
                                     clockwise: true)
        
        let endPath = UIBezierPath(arcCenter: startPoint,
                                   radius: radius,
                                   startAngle: 0,
                                   endAngle: CGFloat(2 * Double.pi),
                                   clockwise: true)
        
        // Set initial path and properties
        rippleLayer.path = startPath.cgPath
        rippleLayer.opacity = 1.0
        
        // Insert below all other sublayers
        view.layer.insertSublayer(rippleLayer, at: 0)
        
        // Create path animation (expanding circle)
        let pathAnimation = CABasicAnimation(keyPath: "path")
        pathAnimation.fromValue = startPath.cgPath
        pathAnimation.toValue = endPath.cgPath
        pathAnimation.duration = duration * 0.8 // Expand slightly faster than full duration
        pathAnimation.timingFunction = CAMediaTimingFunction(name: .easeOut)
        
        // First part of opacity animation - initial fade during expansion
        let initialFadeAnimation = CABasicAnimation(keyPath: "opacity")
        initialFadeAnimation.fromValue = 1.0
        initialFadeAnimation.toValue = 0.7 // Fade to 70% during expansion
        initialFadeAnimation.beginTime = CACurrentMediaTime() + fadeAfter
        initialFadeAnimation.duration = (duration * 0.8) - fadeAfter // Match path animation duration
        initialFadeAnimation.timingFunction = CAMediaTimingFunction(name: .easeIn)
        
        // Group animations for expansion phase
        let expansionGroup = CAAnimationGroup()
        expansionGroup.animations = [pathAnimation, initialFadeAnimation]
        expansionGroup.duration = duration * 0.8
        expansionGroup.fillMode = .forwards
        expansionGroup.isRemovedOnCompletion = false
        
        // Add expansion animations to layer
        rippleLayer.add(expansionGroup, forKey: "expansionPhase")
        
        // Wait for expansion to complete, then do the smooth fade out
        DispatchQueue.main.asyncAfter(deadline: .now() + duration * 0.8) {
            // Second opacity animation - smooth fade out to background
            let fadeOutAnimation = CABasicAnimation(keyPath: "opacity")
            fadeOutAnimation.fromValue = 0.7 // Start from where initial fade ended
            fadeOutAnimation.toValue = 0.0   // Fade completely to match background
            fadeOutAnimation.duration = duration * 0.4 // Use remaining duration for fade
            fadeOutAnimation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            fadeOutAnimation.fillMode = .forwards
            fadeOutAnimation.isRemovedOnCompletion = false
            
            // Add the fade out animation
            rippleLayer.add(fadeOutAnimation, forKey: "fadeOutPhase")
            
            // Clean up after fade out completes
            DispatchQueue.main.asyncAfter(deadline: .now() + duration * 0.4 + 0.1) {
                rippleLayer.removeFromSuperlayer()
            }
        }
    }
}
