//
//  ContentView.swift
//  timely
//
//  Created by Compte invité on 2026-09-28.
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        VStack {
            Image(systemName: "heart")
                .imageScale(.large)
                .foregroundStyle(.red)
            Text("Hello, world!")
        }
        .padding()
    }
}

#Preview {
    ContentView()
}
