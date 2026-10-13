//
//  ContentView.swift
//  timely Watch App
//
//  Created by Compte invité on 2026-09-28.
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            Circle()
                .fill()
                .padding(8)
            
            
            Image(systemName: "cross.case.fill")
                .resizable()
                .scaledToFit()
                .foregroundStyle(.white)
                .padding(45)
        }
        .padding()
    }
}

#Preview {
    ContentView()
    
}
